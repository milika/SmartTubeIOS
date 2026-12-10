import Foundation
import Testing

@testable import SmartTubeIOSCore

@Suite("Most relevant video parsing")
struct MostRelevantVideoParsingTests {
    @Test("does not mark videos from a three tile shelf as most relevant")
    func doesNotMarkThreeTileShelfVideos() async {
        let tiles: [[String: Any]] = (1...3).map { index in
            [
                "tileRenderer": [
                    "contentType": "TILE_CONTENT_TYPE_VIDEO",
                    "contentId": "video\(index)",
                    "onSelectCommand": ["watchEndpoint": ["videoId": "video\(index)"]],
                    "metadata": [
                        "tileMetadataRenderer": ["title": ["simpleText": "Video \(index)"]]
                    ],
                ] as [String: Any]
            ]
        }
        let response: [String: Any] = [
            "contents": [
                "sectionListRenderer": [
                    "contents": [
                        [
                            "shelfRenderer": [
                                "content": [
                                    "horizontalListRenderer": ["items": tiles]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]

        let rows = await InnerTubeAPI().parseVideoGroupRowsForTesting(response)
        let videos = rows.flatMap(\.videos)

        #expect(videos.count == 3)
        let relevanceFlags = videos.map(\.isMostRelevant)
        #expect(relevanceFlags == [false, false, false])
    }

    @Test("marks videos from a shelf whose tile count is not three as most relevant")
    func marksNonThreeTileShelfVideos() async {
        let tiles: [[String: Any]] = (1...2).map { index in
            [
                "tileRenderer": [
                    "contentType": "TILE_CONTENT_TYPE_VIDEO",
                    "contentId": "video\(index)",
                    "onSelectCommand": ["watchEndpoint": ["videoId": "video\(index)"]],
                    "metadata": [
                        "tileMetadataRenderer": ["title": ["simpleText": "Video \(index)"]]
                    ],
                ] as [String: Any]
            ]
        }
        let response: [String: Any] = [
            "contents": [
                "sectionListRenderer": [
                    "contents": [
                        [
                            "shelfRenderer": [
                                "content": [
                                    "horizontalListRenderer": ["items": tiles]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]

        let rows = await InnerTubeAPI().parseVideoGroupRowsForTesting(response)
        let videos = rows.flatMap(\.videos)

        #expect(videos.count == 2)
        #expect(videos.map(\.isMostRelevant) == [true, true])
    }
}
