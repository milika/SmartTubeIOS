import Foundation
import Testing

@testable import SmartTubeIOSCore

@Suite("Search client-side sort (#178)")
struct SearchClientSortTests {

    private func video(_ id: String, daysAgo: Int? = nil, views: Int? = nil) -> Video {
        Video(
            id: id, title: id, channelTitle: "ch", viewCount: views,
            publishedAt: daysAgo.map { Date(timeIntervalSince1970: 1_000_000_000 - Double($0) * 86_400) })
    }

    @Test("upload date sorts newest first, undated last, ties stable")
    func uploadDate() {
        let input = [video("old", daysAgo: 200), video("none"), video("new", daysAgo: 1), video("tie", daysAgo: 1)]
        let out = SearchViewModel.applyClientSort(input, order: .uploadDate).map(\.id)
        #expect(out == ["new", "tie", "old", "none"])
    }

    @Test("view count sorts highest first")
    func viewCount() {
        let input = [video("a", views: 5), video("b", views: 50), video("c")]
        #expect(SearchViewModel.applyClientSort(input, order: .viewCount).map(\.id) == ["b", "a", "c"])
    }

    @Test("relevance and rating keep YouTube's order")
    func untouched() {
        let input = [video("a", daysAgo: 9), video("b", daysAgo: 1)]
        #expect(SearchViewModel.applyClientSort(input, order: .relevance).map(\.id) == ["a", "b"])
        #expect(SearchViewModel.applyClientSort(input, order: .rating).map(\.id) == ["a", "b"])
    }
}
