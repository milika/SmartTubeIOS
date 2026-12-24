import Foundation
import os

private let tubeLog = Logger(subsystem: appSubsystem, category: "InnerTube")

// MARK: - Shorts feed
//
// The feed behind YouTube's own Shorts player. `reel/reel_item_watch` without a video starts
// it and returns the first Short, and `reel/reel_watch_sequence` returns about ten more per
// page. With the Bearer token of the TV client it is the feed of the signed-in account.

extension InnerTubeAPI {

    /// Marks continuation tokens of this feed for `fetchShortsMore`.
    static let shortsFeedTokenPrefix = "reel:"

    /// Starts a new Shorts feed.
    func fetchShortsFeed() async throws -> VideoGroup {
        var body = makeBody(client: tvClientContext)
        body["inputType"] = "REEL_WATCH_INPUT_TYPE_SEEDLESS"
        body["params"] = "CA8%3D"
        body["disablePlayerResponse"] = true
        let data = try await postTV(endpoint: "reel/reel_item_watch", body: body)
        let signedIn = Self.isSignedInResponse(data)
        tubeLog.notice("fetchShortsFeed: signedIn=\(signedIn, privacy: .public)")
        guard let token = data["sequenceContinuation"] as? String else {
            throw APIError.decodingError("Shorts feed has no continuation")
        }
        let first = (data["replacementEndpoint"] as? [String: Any]).flatMap(Self.shortsFeedVideo)
        return try await fetchShortsFeedPage(token: token, first: first)
    }

    /// `token` comes without `shortsFeedTokenPrefix`.
    func fetchShortsFeedPage(token: String, first: Video? = nil) async throws -> VideoGroup {
        var body = makeBody(client: tvClientContext)
        body["sequenceParams"] = token
        let data = try await postTV(endpoint: "reel/reel_watch_sequence", body: body)
        let entries = (data["entries"] as? [[String: Any]] ?? [])
            .compactMap { $0["command"] as? [String: Any] }
            .compactMap(Self.shortsFeedVideo)
        var seen = Set<String>()
        let shorts = ([first].compactMap { $0 } + entries).filter { seen.insert($0.id).inserted }
        tubeLog.notice("fetchShortsFeedPage → \(shorts.count, privacy: .public) shorts")
        return VideoGroup(
            title: "Shorts", videos: await addingDetails(to: shorts),
            nextPageToken: (data["continuation"] as? String).map { Self.shortsFeedTokenPrefix + $0 })
    }

    /// The Short that a feed command opens, without title and channel. `nil` for ads.
    static func shortsFeedVideo(_ command: [String: Any]) -> Video? {
        guard let endpoint = command["reelWatchEndpoint"] as? [String: Any],
            let id = endpoint["videoId"] as? String,
            endpoint["videoType"] as? String != "REEL_VIDEO_TYPE_AD",
            endpoint["adClientParams"] == nil
        else { return nil }
        let thumbnails = (endpoint["thumbnail"] as? [String: Any])?["thumbnails"] as? [[String: Any]]
        let thumbnail = thumbnails?.last
        let width = thumbnail?["width"] as? Int ?? 0
        let height = thumbnail?["height"] as? Int ?? 0
        return Video(
            id: id, title: "", channelTitle: "",
            thumbnailURL: (thumbnail?["url"] as? String).flatMap { URL(string: $0) },
            isShort: true, hasPortraitThumbnail: height > width)
    }

    /// The feed has no titles and channels, so they are requested for each Short.
    private func addingDetails(to shorts: [Video]) async -> [Video] {
        let detailed = await withTaskGroup(of: Video.self, returning: [String: Video].self) { group in
            for short in shorts {
                group.addTask { await self.addingDetails(to: short) }
            }
            var result: [String: Video] = [:]
            for await short in group { result[short.id] = short }
            return result
        }
        return shorts.map { detailed[$0.id] ?? $0 }
    }

    /// Sent without the account, so it cannot count as a watch.
    private func addingDetails(to short: Video) async -> Video {
        var body = makeBody(client: tvClientContext)
        body["playerRequest"] = ["videoId": short.id]
        body["disablePlayerResponse"] = true
        let header = "overlay.reelPlayerOverlayRenderer.reelPlayerHeaderSupportedRenderers.reelPlayerHeaderRenderer"
        let fields = ["reelTitleText", "channelTitleText", "channelNavigationEndpoint", "timestampText"]
        guard
            let data = try? await postTV(
                endpoint: "reel/reel_item_watch", body: body, useAuth: false,
                fieldMask: fields.map { "\(header).\($0)" }.joined(separator: ","))
        else { return short }
        return addingDetails(data, to: short)
    }

    func addingDetails(_ data: [String: Any], to short: Video) -> Video {
        let overlay = (data["overlay"] as? [String: Any])?["reelPlayerOverlayRenderer"] as? [String: Any]
        let renderers = overlay?["reelPlayerHeaderSupportedRenderers"] as? [String: Any]
        guard let header = renderers?["reelPlayerHeaderRenderer"] as? [String: Any] else { return short }
        func text(_ key: String) -> String? {
            (header[key] as? [String: Any]).flatMap { extractText($0) }
        }
        let channel = (header["channelNavigationEndpoint"] as? [String: Any])?["browseEndpoint"] as? [String: Any]
        var short = short
        short.title = text("reelTitleText") ?? ""
        short.channelTitle = text("channelTitleText") ?? ""
        short.channelId = channel?["browseId"] as? String
        short.publishedTimeText = text("timestampText")
        return short
    }

    private static func isSignedInResponse(_ data: [String: Any]) -> Bool {
        let context = data["responseContext"] as? [String: Any]
        let services = context?["serviceTrackingParams"] as? [[String: Any]] ?? []
        return services.flatMap { $0["params"] as? [[String: Any]] ?? [] }
            .contains { $0["key"] as? String == "logged_in" && $0["value"] as? String == "1" }
    }
}
