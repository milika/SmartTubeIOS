import CryptoKit
import Foundation
import ImageIO
import SmartTubeIOSCore

// MARK: - AvatarImageStore
//
// Channel pictures by URL, in memory and on disk. `image(for:)` answers immediately, so a
// picture that was shown before is there on the first frame, also after a relaunch.
// (`AsyncImage` starts from its placeholder every time it appears.)
//
// Storage is a fixed-size buffer: once full, each new picture replaces the ones that have
// gone unused the longest.

@MainActor
final class AvatarImageStore {
    static let shared = AvatarImageStore()

    private struct File {
        let url: URL
        let bytes: Int
    }

    /// Pixels of the largest size a picture is shown at (88 points at 3x).
    private static let maxPixels = 264

    private let memory = NSCache<NSURL, CGImage>()
    private var downloads: [URL: Task<Data?, Never>] = [:]
    private let directory: URL
    private let maxBytes: Int
    /// What is on disk, least recently used first.
    private var files: [File] = []

    init(
        directory: URL = URL.cachesDirectory.appending(path: "st-avatars", directoryHint: .isDirectory),
        maxBytes: Int = 5 * 1024 * 1024
    ) {
        self.directory = directory
        self.maxBytes = maxBytes
        memory.totalCostLimit = 10 * 1024 * 1024
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        files = Self.filesByLastUse(in: directory)
        deleteLeastRecentlyUsed()
    }

    /// The picture if it is in memory or on disk. The files are a few kilobytes, so reading
    /// one here is quicker than a frame.
    func image(for url: URL) -> CGImage? {
        if let image = memory.object(forKey: url as NSURL) { return image }
        let file = file(for: url)
        guard let data = try? Data(contentsOf: file) else { return nil }
        // The modification date records the last use for the next launch.
        try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: file.path)
        markUsed(file, bytes: data.count)
        return remember(data, for: url)
    }

    /// The picture, downloaded if needed. Simultaneous callers share one download.
    func load(_ url: URL) async -> CGImage? {
        if let image = image(for: url) { return image }
        if let download = downloads[url] {
            // The caller that started the download may not have saved it yet.
            let data = await download.value
            return image(for: url) ?? data.flatMap { remember($0, for: url) }
        }
        let download = Task { await Self.download(url) }
        downloads[url] = download
        let data = await download.value
        downloads[url] = nil
        guard let data, let image = remember(data, for: url) else { return nil }
        save(data, for: url)
        return image
    }

    func save(_ data: Data, for url: URL) {
        let file = file(for: url)
        guard (try? data.write(to: file, options: .atomic)) != nil else { return }
        markUsed(file, bytes: data.count)
        deleteLeastRecentlyUsed()
    }

    func isOnDisk(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: file(for: url).path)
    }

    private func markUsed(_ file: URL, bytes: Int) {
        files.removeAll { $0.url.lastPathComponent == file.lastPathComponent }
        files.append(File(url: file, bytes: bytes))
    }

    private func deleteLeastRecentlyUsed() {
        var total = files.reduce(0) { $0 + $1.bytes }
        while total > maxBytes, let oldest = files.first {
            try? FileManager.default.removeItem(at: oldest.url)
            files.removeFirst()
            total -= oldest.bytes
        }
    }

    private func remember(_ data: Data, for url: URL) -> CGImage? {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.maxPixels,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
            let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        memory.setObject(image, forKey: url as NSURL, cost: image.bytesPerRow * image.height)
        return image
    }

    private func file(for url: URL) -> URL {
        let hash = SHA256.hash(data: Data(url.absoluteString.utf8))
        return directory.appending(path: hash.map { String(format: "%02x", $0) }.joined())
    }

    private nonisolated static func download(_ url: URL) async -> Data? {
        guard let (data, response) = try? await URLSession.shared.data(from: url),
            (response as? HTTPURLResponse)?.statusCode == 200
        else { return nil }
        return data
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
