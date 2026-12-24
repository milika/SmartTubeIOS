import Testing

@testable import SmartTubeIOSCore

@MainActor
@Suite("ShortsFeedLayout")
struct ShortsFeedLayoutTests {

    private func videos(_ range: Range<Int>) -> [Video] {
        range.map { Video(id: "v\($0)", title: "", channelTitle: "") }
    }

    private func shorts(_ range: Range<Int>) -> [Video] {
        range.map { Video(id: "s\($0)", title: "", channelTitle: "", isShort: true) }
    }

    /// Videos and Shorts per block, such as "4+4 2+0".
    private func summary(_ layout: ShortsFeedLayout) -> String {
        layout.blocks.map { "\($0.videos.count)+\($0.shorts.count)" }.joined(separator: " ")
    }

    @Test("four Shorts follow every four videos")
    func places() {
        let layout = ShortsFeedLayout()
        layout.update(videos: videos(0..<10), shorts: shorts(0..<20), columns: 1, hasMore: true)
        #expect(summary(layout) == "4+4 4+4 2+0")
        #expect(layout.blocks[1].shorts.map(\.id) == ["s4", "s5", "s6", "s7"])
    }

    @Test("groups only follow full rows")
    func fullRows() {
        let layout = ShortsFeedLayout()
        layout.update(videos: videos(0..<12), shorts: shorts(0..<8), columns: 3, hasMore: true)
        #expect(summary(layout) == "6+4 6+4")
    }

    @Test("fewer than four Shorts wait for the next page, and are placed at the end of the feed")
    func leftovers() {
        let layout = ShortsFeedLayout()
        layout.update(videos: videos(0..<5), shorts: shorts(0..<3), columns: 1, hasMore: true)
        #expect(summary(layout) == "5+0")
        layout.update(videos: videos(0..<5), shorts: shorts(0..<3), columns: 1, hasMore: false)
        #expect(summary(layout) == "4+3 1+0")
        layout.update(videos: videos(0..<5), shorts: shorts(0..<13), columns: 1, hasMore: false)
        #expect(summary(layout) == "4+4 1+4 0+4 0+1")
    }

    @Test("a feed with only Shorts shows them all")
    func onlyShorts() {
        let layout = ShortsFeedLayout()
        layout.update(videos: [], shorts: shorts(0..<6), columns: 1, hasMore: true)
        #expect(summary(layout) == "0+4 0+2")
    }

    @Test("Shorts that load later go below the videos already seen")
    func keepsPosition() {
        let layout = ShortsFeedLayout()
        layout.update(videos: videos(0..<12), shorts: shorts(0..<4), columns: 1, hasMore: true)
        layout.markSeen("v9")
        layout.update(videos: videos(0..<16), shorts: shorts(0..<12), columns: 1, hasMore: true)
        #expect(summary(layout) == "4+4 8+4 4+4")
    }

    @Test("a hidden Short is replaced in place")
    func replacesHidden() {
        let layout = ShortsFeedLayout()
        layout.update(videos: videos(0..<4), shorts: shorts(0..<6), columns: 1, hasMore: true)
        layout.markSeen("v3")
        layout.update(videos: videos(0..<4), shorts: shorts(1..<6), columns: 1, hasMore: true)
        #expect(layout.blocks.first?.shorts.map(\.id) == ["s1", "s2", "s3", "s4"])
    }

    @Test("a new feed starts over")
    func newFeed() {
        let layout = ShortsFeedLayout()
        layout.update(videos: videos(0..<8), shorts: [], columns: 1, hasMore: true)
        layout.markSeen("v7")
        layout.update(videos: videos(20..<28), shorts: shorts(0..<8), columns: 1, hasMore: true)
        #expect(summary(layout) == "4+4 4+4")
    }
}
