import Foundation

// MARK: - ChannelAvatarStore
//
// Channel picture URLs by channel ID. YouTube's TV feeds name a video's channel but have
// no picture of it, so each channel is looked up once and remembered across launches.

@MainActor
public final class ChannelAvatarStore {
    public static let shared = ChannelAvatarStore()

    public static let maxEntries = 500
    /// Channels can change their picture, so it is looked up again after a week.
    static let maxAge: TimeInterval = 7 * 24 * 3600
    private static let defaultsKey = "com.smarttube.channelAvatars"

    private struct Entry: Codable {
        let url: URL
        let storedAt: Date
    }

    private var entries: [String: Entry] = [:]
    private var lookups: [String: Task<URL?, Never>] = [:]
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: Self.defaultsKey),
            let decoded = try? JSONDecoder().decode([String: Entry].self, from: data)
        {
            entries = decoded
        }
    }

    /// The remembered URL, even one that is due to be looked up again.
    public func cachedURL(for channelId: String) -> URL? {
        entries[channelId]?.url
    }

    /// The remembered URL, or the result of `fetch` if there is none or it is older than
    /// `maxAge`. If `fetch` fails, an old URL is kept. Callers asking for the same channel at
    /// the same time share one lookup. Failures are not remembered.
    public func url(
        for channelId: String, now: Date = Date(), fetch: @escaping @Sendable (String) async throws -> URL?
    ) async -> URL? {
        if let entry = entries[channelId], now.timeIntervalSince(entry.storedAt) < Self.maxAge { return entry.url }
        if let lookup = lookups[channelId] { return await lookup.value }
        let lookup = Task<URL?, Never> { (try? await fetch(channelId)).map { Self.thumbnail($0) } }
        lookups[channelId] = lookup
        let url = await lookup.value
        lookups[channelId] = nil
        if let url { store(url, for: channelId, at: now) }
        return url ?? cachedURL(for: channelId)
    }

    private func store(_ url: URL, for channelId: String, at date: Date) {
        entries[channelId] = Entry(url: url, storedAt: date)
        if entries.count > Self.maxEntries, let oldest = entries.min(by: { $0.value.storedAt < $1.value.storedAt }) {
            entries[oldest.key] = nil
        }
        if let data = try? JSONEncoder().encode(entries) { defaults.set(data, forKey: Self.defaultsKey) }
    }

    /// Asks for a 176-pixel picture. YouTube's URLs name the size (`=s900-c-k…`) and are
    /// often for one far larger than the icon it is shown as.
    nonisolated static func thumbnail(_ url: URL) -> URL {
        let resized = url.absoluteString.replacingOccurrences(of: #"=s\d+"#, with: "=s176", options: .regularExpression)
        return URL(string: resized.hasPrefix("//") ? "https:\(resized)" : resized) ?? url
    }
}
