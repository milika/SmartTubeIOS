import Foundation
import Observation

// MARK: - ShortsFeedLayout

/// Places groups of four Shorts between the videos of a feed.
///
/// A group keeps its place while more pages load, and new groups only go below the videos
/// that were already on screen, so the feed never moves under the user's finger.
@MainActor
@Observable
public final class ShortsFeedLayout {
    public static let groupSize = 4
    /// Videos between two groups, rounded up to full rows.
    private static let videosBetweenGroups = 4

    /// Videos, followed by a group of Shorts (empty if there is none).
    public struct Block: Identifiable, Equatable, Sendable {
        public let id: String
        public var videos: [Video]
        public var shorts: [Video]

        public init(id: String, videos: [Video], shorts: [Video]) {
            self.id = id
            self.videos = videos
            self.shorts = shorts
        }
    }

    public private(set) var blocks: [Block] = []

    /// IDs of the Shorts in each group, by the ID of the video above it.
    @ObservationIgnored private var groups: [String: [String]] = [:]
    @ObservationIgnored private var lastSeen = -1
    @ObservationIgnored private var videoIDs: [String] = []
    @ObservationIgnored private var columns = 0

    public init() {}

    /// Call when a video comes on screen.
    public func markSeen(_ videoID: String) {
        guard let index = videoIDs.firstIndex(of: videoID) else { return }
        lastSeen = max(lastSeen, index)
    }

    /// `hasMore` is false once the feed has no more pages. Shorts that are left over then
    /// also get a place, even if they do not fill a group.
    public func update(videos: [Video], shorts: [Video], columns: Int, hasMore: Bool) {
        if videos.first?.id != videoIDs.first || columns != self.columns {
            groups = [:]
            lastSeen = -1
        }
        videoIDs = videos.map(\.id)
        self.columns = columns

        let shortsByID = Dictionary(shorts.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let present = Set(videoIDs)
        groups = groups.filter { present.contains($0.key) }
            .mapValues { $0.filter { shortsByID[$0] != nil } }
            .filter { !$0.value.isEmpty }
        var used = Set(groups.values.joined())
        var unused = shorts.filter { used.insert($0.id).inserted }[...]

        let rowLength = max(columns, 1)
        let step = (Self.videosBetweenGroups + rowLength - 1) / rowLength * rowLength
        var result: [Block] = []
        var pending: [Video] = []
        for (index, video) in videos.enumerated() {
            pending.append(video)
            var ids = groups[video.id] ?? []
            let isFree = pending.count % step == 0 && index >= lastSeen
            let canFill = unused.count >= Self.groupSize || (!hasMore && !unused.isEmpty)
            guard !ids.isEmpty || (isFree && canFill) else { continue }
            let added = unused.prefix(Self.groupSize - ids.count)
            unused = unused.dropFirst(added.count)
            ids += added.map(\.id)
            groups[video.id] = ids
            result.append(Block(id: pending[0].id, videos: pending, shorts: ids.compactMap { shortsByID[$0] }))
            pending = []
        }

        var rest: [Video] = videos.isEmpty || !hasMore ? Array(unused) : []
        if !pending.isEmpty {
            result.append(Block(id: pending[0].id, videos: pending, shorts: Array(rest.prefix(Self.groupSize))))
            rest = Array(rest.dropFirst(Self.groupSize))
        }
        while !rest.isEmpty {
            let group = Array(rest.prefix(Self.groupSize))
            result.append(Block(id: "shorts-\(group[0].id)", videos: [], shorts: group))
            rest = Array(rest.dropFirst(Self.groupSize))
        }
        if result != blocks { blocks = result }
    }
}
