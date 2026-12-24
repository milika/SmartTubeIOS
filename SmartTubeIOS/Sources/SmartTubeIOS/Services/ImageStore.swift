import CryptoKit
import Foundation
import ImageIO
import SmartTubeIOSCore

// MARK: - ImageStore
//
// Pictures by URL, in memory and on disk, so one that was shown before does not load again.
// (`AsyncImage` starts from its placeholder every time it appears.)
//
// Each store is a fixed-size buffer: once full, a new picture replaces the ones that have
// gone unused the longest.

@MainActor
final class ImageStore {
    static let avatars = ImageStore(
        directory: cacheDirectory("st-avatars"), maxBytes: 5 * megabyte, maxMemory: 10 * megabyte, maxPixels: 264)
    /// A video can get a new thumbnail at the same URL, so these are downloaded again after a week.
    /// `SettingsStore` sets `maxBytes` at launch; until then nothing is deleted.
    static let thumbnails = ImageStore(
        directory: cacheDirectory("st-thumbnails"), maxBytes: .max, maxMemory: 80 * megabyte,
        maxPixels: 1280, maxAge: 7 * 24 * 3600)

    enum Download: Sendable {
        case data(Data)
        /// The server has no such picture.
        case missing
        case failed
    }

    private struct File: Sendable {
        let url: URL
        let bytes: Int
    }

    /// `CGImage` is immutable, so it can be decoded off the main actor and handed over.
    private struct Loaded: @unchecked Sendable {
        var image: CGImage?
        var bytes = 0
        var isMissing = false
    }

    static let megabyte = 1024 * 1024

    private let memory = NSCache<NSURL, CGImage>()
    private var loads: [URL: Task<Loaded, Never>] = [:]
    /// Pictures the server does not have, so they are not asked for again until a relaunch.
    private var missing: Set<URL> = []
    /// What is on disk, least recently used first.
    private var files: [File] = []

    private let directory: URL
    /// Most bytes on disk. Lowering it deletes pictures right away.
    var maxBytes: Int {
        didSet { deleteLeastRecentlyUsed() }
    }
    private let maxPixels: Int
    private let maxAge: TimeInterval
    private let download: @Sendable (URL) async -> Download

    /// `maxPixels` limits the longer side of the pictures in memory.
    init(
        directory: URL, maxBytes: Int, maxMemory: Int, maxPixels: Int, maxAge: TimeInterval = .infinity,
        download: @escaping @Sendable (URL) async -> Download = { await ImageStore.fetch($0) }
    ) {
        self.directory = directory
        self.maxBytes = maxBytes
        self.maxPixels = maxPixels
        self.maxAge = maxAge
        self.download = download
        memory.totalCostLimit = maxMemory
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        files = Self.filesByLastUse(in: directory)
        deleteLeastRecentlyUsed()
    }

    func imageInMemory(_ url: URL) -> CGImage? {
        memory.object(forKey: url as NSURL)
    }

    /// The picture if it is in memory or on disk. Reads the file on the main actor, so only
    /// for small pictures.
    func image(for url: URL) -> CGImage? {
        if let image = imageInMemory(url) { return image }
        let file = file(for: url)
        guard let (image, bytes) = Self.read(file, maxPixels: maxPixels) else { return nil }
        markUsed(file, bytes: bytes)
        remember(image, for: url)
        return image
    }

    /// The picture, downloaded if needed. Simultaneous callers share one download.
    func load(_ url: URL) async -> CGImage? {
        if let image = imageInMemory(url) { return image }
        if missing.contains(url) { return nil }
        if let load = loads[url] { return await load.value.image }

        let file = file(for: url)
        // The picture of a live stream changes while it runs.
        let maxAge = url.lastPathComponent.contains("_live") ? min(maxAge, 600) : maxAge
        let load = Task { [maxPixels, download] in
            await Self.load(url, file: file, maxPixels: maxPixels, maxAge: maxAge, download: download)
        }
        loads[url] = load
        let loaded = await load.value
        loads[url] = nil
        if loaded.isMissing { missing.insert(url) }
        guard let image = loaded.image else { return nil }
        remember(image, for: url)
        markUsed(file, bytes: loaded.bytes)
        deleteLeastRecentlyUsed()
        return image
    }

    func isOnDisk(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: file(for: url).path)
    }

    var bytesOnDisk: Int {
        files.reduce(0) { $0 + $1.bytes }
    }

    func clear() {
        for file in files { try? FileManager.default.removeItem(at: file.url) }
        files = []
        missing = []
        memory.removeAllObjects()
    }

    // MARK: Buffer

    private func remember(_ image: CGImage, for url: URL) {
        memory.setObject(image, forKey: url as NSURL, cost: image.bytesPerRow * image.height)
    }

    private func markUsed(_ file: URL, bytes: Int) {
        files.removeAll { $0.url.lastPathComponent == file.lastPathComponent }
        files.append(File(url: file, bytes: bytes))
    }

    private func deleteLeastRecentlyUsed() {
        var total = bytesOnDisk
        while total > maxBytes, let oldest = files.first {
            try? FileManager.default.removeItem(at: oldest.url)
            files.removeFirst()
            total -= oldest.bytes
        }
    }

    private func file(for url: URL) -> URL {
        let hash = SHA256.hash(data: Data(url.absoluteString.utf8))
        return directory.appending(path: hash.map { String(format: "%02x", $0) }.joined())
    }

    // MARK: Off the main actor

    private nonisolated static func load(
        _ url: URL, file: URL, maxPixels: Int, maxAge: TimeInterval, download: @Sendable (URL) async -> Download
    ) async -> Loaded {
        let created = (try? file.resourceValues(forKeys: [.creationDateKey]))?.creationDate
        let saved = read(file, maxPixels: maxPixels).map { Loaded(image: $0.image, bytes: $0.bytes) }
        if let saved, let created, Date().timeIntervalSince(created) < maxAge { return saved }

        switch await download(url) {
        case .data(let data):
            guard let image = decode(data, maxPixels: maxPixels) else { return saved ?? Loaded() }
            // The old file goes first, so the new one gets its own creation date.
            try? FileManager.default.removeItem(at: file)
            try? data.write(to: file, options: .atomic)
            return Loaded(image: image, bytes: data.count)
        case .missing: return saved ?? Loaded(isMissing: true)
        case .failed: return saved ?? Loaded()
        }
    }

    private nonisolated static func read(_ file: URL, maxPixels: Int) -> (image: CGImage, bytes: Int)? {
        guard let data = try? Data(contentsOf: file), let image = decode(data, maxPixels: maxPixels) else { return nil }
        // The modification date records the last use for the next launch.
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
        return (image, data.count)
    }

    private nonisolated static func decode(_ data: Data, maxPixels: Int) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixels,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    /// Without `URLCache`, which would keep a second copy of every picture on disk.
    private nonisolated static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    private nonisolated static func fetch(_ url: URL) async -> Download {
        guard let (data, response) = try? await session.data(from: url) else { return .failed }
        switch (response as? HTTPURLResponse)?.statusCode {
        case 200: return .data(data)
        case 404: return .missing
        default: return .failed
        }
    }

    private static func cacheDirectory(_ name: String) -> URL {
        URL.cachesDirectory.appending(path: name, directoryHint: .isDirectory)
    }

    private static func filesByLastUse(in directory: URL) -> [File] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .fileSizeKey]
        let urls = try? FileManager.default.contentsOfDirectory(
            at: directory, includingPropertiesForKeys: Array(keys))
        return (urls ?? [])
            .map { url in
                let values = try? url.resourceValues(forKeys: keys)
                let lastUse = values?.contentModificationDate ?? .distantPast
                return (lastUse, File(url: url, bytes: values?.fileSize ?? 0))
            }
            .sorted { $0.0 < $1.0 }
            .map { $0.1 }
    }
}
