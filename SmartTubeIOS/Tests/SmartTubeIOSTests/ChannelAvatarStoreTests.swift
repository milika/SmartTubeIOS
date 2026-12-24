import Foundation
import Testing

@testable import SmartTubeIOSCore

@MainActor
@Suite("ChannelAvatarStore")
struct ChannelAvatarStoreTests {

    private actor Fetcher {
        private(set) var count = 0
        let result: URL?

        init(_ result: URL?) { self.result = result }

        func fetch() -> URL? {
            count += 1
            return result
        }
    }

    private let picture = URL(string: "https://yt3.googleusercontent.com/abc=s900-c-k-no-rj")!
    private let smallPicture = URL(string: "https://yt3.googleusercontent.com/abc=s176-c-k-no-rj")!

    private func withDefaults(_ body: @MainActor (UserDefaults) async -> Void) async {
        let suite = "ChannelAvatarStoreTests-\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        await body(defaults)
        defaults.removePersistentDomain(forName: suite)
    }

    @Test("looks a channel up once, asks for a small picture and remembers it across launches")
    func remembers() async {
        await withDefaults { defaults in
            let fetcher = Fetcher(picture)
            let store = ChannelAvatarStore(defaults: defaults)
            #expect(await store.url(for: "UC1") { _ in await fetcher.fetch() } == smallPicture)
            #expect(await store.url(for: "UC1") { _ in await fetcher.fetch() } == smallPicture)
            #expect(await fetcher.count == 1)
            #expect(ChannelAvatarStore(defaults: defaults).cachedURL(for: "UC1") == smallPicture)
        }
    }

    @Test("looks a channel up again after a failure")
    func retriesFailures() async {
        await withDefaults { defaults in
            let fetcher = Fetcher(nil)
            let store = ChannelAvatarStore(defaults: defaults)
            #expect(await store.url(for: "UC1") { _ in await fetcher.fetch() } == nil)
            #expect(await store.url(for: "UC1") { _ in await fetcher.fetch() } == nil)
            #expect(await fetcher.count == 2)
        }
    }

    @Test("forgets a picture after a week")
    func expires() async {
        await withDefaults { defaults in
            let fetcher = Fetcher(picture)
            let store = ChannelAvatarStore(defaults: defaults)
            let start = Date(timeIntervalSince1970: 0)
            _ = await store.url(for: "UC1", now: start) { _ in await fetcher.fetch() }
            #expect(store.cachedURL(for: "UC1", now: start.addingTimeInterval(60)) == smallPicture)
            #expect(store.cachedURL(for: "UC1", now: start.addingTimeInterval(ChannelAvatarStore.maxAge)) == nil)
        }
    }
}
