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
    
    @Test("marks videos from a shelf whose tile count is not three as most relevant")
    func marksNonThreeTileShelfVideosIsMostRelevant() async {
        let tiles: [[String: Any]] = (1...4).map { index in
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

        #expect(videos.count == 4)
        #expect(videos.map(\.isMostRelevant) == [true, true, true, true])
    }
    
    @Test("marks videos from a multiple shelfs")
    func marksIsMostRelevantFromMutltipleShelfs() async {
        let mostRelevantTiles: [[String: Any]] = (1...4).map { index in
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
        let regularTiles: [[String: Any]] = (5...7).map { index in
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
                                    "horizontalListRenderer": ["items": mostRelevantTiles]
                                ]
                            ]
                        ],
                        [
                            "shelfRenderer": [
                                "content": [
                                    "horizontalListRenderer": ["items": regularTiles]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        ]

        let rows = await InnerTubeAPI().parseVideoGroupRowsForTesting(response)
        let videos = rows.flatMap(\.videos)

        #expect(videos.count == 7)
        #expect(videos.map(\.isMostRelevant) == [true, true, true, true, false, false, false])
    }

    @Test("keeps a duplicated video if present in most relevant shelf")
    func keepsDuplicatedVideoPresentInFirstRelevantAndLaterThreeTileShelf() async {
        func tile(_ id: String) -> [String: Any] {
            [
                "tileRenderer": [
                    "contentType": "TILE_CONTENT_TYPE_VIDEO",
                    "contentId": id,
                    "onSelectCommand": ["watchEndpoint": ["videoId": id]],
                    "metadata": [
                        "tileMetadataRenderer": ["title": ["simpleText": "Video \\(id)"]]
                    ],
                ] as [String: Any]
            ]
        }

        let firstShelfTiles = [tile("shared-video"), tile("first-2"), tile("first-3"), tile("first-4")]
        let secondShelfTiles = [tile("shared-video"), tile("second-2"), tile("second-3")]
        let response: [String: Any] = [
            "contents": [
                "sectionListRenderer": [
                    "contents": [
                        [
                            "shelfRenderer": [
                                "content": [
                                    "horizontalListRenderer": ["items": firstShelfTiles]
                                ]
                            ]
                        ],
                        [
                            "shelfRenderer": [
                                "content": [
                                    "horizontalListRenderer": ["items": secondShelfTiles]
                                ]
                            ]
                        ],
                    ]
                ]
            ]
        ]

        let rows = await InnerTubeAPI().parseVideoGroupRowsForTesting(response)
        let videos = rows.flatMap(\.videos)

        #expect(videos.map(\.id) == ["shared-video", "first-2", "first-3", "first-4", "shared-video", "second-2", "second-3"])
        #expect(videos.map(\.isMostRelevant) == [true, true, true, true, false, false, false])
    }
}
