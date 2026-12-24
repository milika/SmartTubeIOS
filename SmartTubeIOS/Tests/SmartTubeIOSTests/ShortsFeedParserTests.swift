import Foundation
import Testing

@testable import SmartTubeIOSCore

@Suite("Shorts feed parsing")
struct ShortsFeedParserTests {

    private func command(_ extra: [String: Any] = [:]) -> [String: Any] {
        let thumbnail: [String: Any] = [
            "url": "https://i.ytimg.com/vi/abc/frame0.jpg", "width": 1080, "height": 1920,
        ]
        let endpoint: [String: Any] = [
            "videoId": "abc", "videoType": "REEL_VIDEO_TYPE_VIDEO", "thumbnail": ["thumbnails": [thumbnail]],
        ]
        return ["reelWatchEndpoint": endpoint.merging(extra) { $1 }]
    }

    @Test("an entry becomes a Short with a portrait thumbnail")
    func entry() throws {
        let short = try #require(InnerTubeAPI.shortsFeedVideo(command()))
        #expect(short.id == "abc")
        #expect(short.isShort)
        #expect(short.hasPortraitThumbnail)
    }

    @Test("ads are left out")
    func ads() {
        #expect(InnerTubeAPI.shortsFeedVideo(command(["videoType": "REEL_VIDEO_TYPE_AD"])) == nil)
        #expect(InnerTubeAPI.shortsFeedVideo(command(["adClientParams": ["isAd": true]])) == nil)
    }

    @Test("title and channel come from the header of the Short")
    func details() async throws {
        let json = """
            {"overlay": {"reelPlayerOverlayRenderer": {"reelPlayerHeaderSupportedRenderers":
            {"reelPlayerHeaderRenderer": {
            "reelTitleText": {"runs": [{"text": "Stone Maker "}, {"text": "#shorts"}]},
            "channelTitleText": {"runs": [{"text": "@builder"}]},
            "channelNavigationEndpoint": {"browseEndpoint": {"browseId": "UC1"}},
            "timestampText": {"simpleText": "11 days ago"}}}}}}
            """
        let short = try #require(InnerTubeAPI.shortsFeedVideo(command()))
        let detailed = try await InnerTubeAPI().addingDetails(json: json, to: short)
        #expect(detailed.title == "Stone Maker #shorts")
        #expect(detailed.channelTitle == "@builder")
        #expect(detailed.channelId == "UC1")
        #expect(detailed.publishedTimeText == "11 days ago")
    }
}

extension InnerTubeAPI {
    /// Parses inside the actor, because a JSON dictionary cannot be passed to it.
    fileprivate func addingDetails(json: String, to short: Video) throws -> Video {
        let data = try JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any]
        return addingDetails(data ?? [:], to: short)
    }
}
