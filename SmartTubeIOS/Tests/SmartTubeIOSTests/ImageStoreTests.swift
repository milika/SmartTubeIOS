import Foundation
import Testing

@testable import SmartTubeIOS

@MainActor
@Suite("ImageStore")
struct ImageStoreTests {

    /// A 1×1 PNG.
    private static let png =
        Data(
            base64Encoded:
                "iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg=="
        ) ?? Data()

    private actor Server {
        private(set) var requests = 0
        private var response: ImageStore.Download

        init(_ response: ImageStore.Download) { self.response = response }

        func respond(with response: ImageStore.Download) { self.response = response }

        func get() -> ImageStore.Download {
            requests += 1
            return response
        }
    }

    private func url(_ name: String) -> URL {
        URL(string: "https://example.com/\(name)") ?? URL(filePath: name)
    }

    private func withDirectory(_ body: @MainActor (URL) async -> Void) async {
        let directory = FileManager.default.temporaryDirectory.appending(path: "ImageStoreTests-\(UUID())")
        await body(directory)
        try? FileManager.default.removeItem(at: directory)
    }

    /// `capacity` is the number of test pictures that fit on disk.
    private func makeStore(
        _ directory: URL, capacity: Int, maxAge: TimeInterval = .infinity,
        server: Server = Server(.data(ImageStoreTests.png))
    ) -> ImageStore {
        ImageStore(
            directory: directory, maxBytes: capacity * Self.png.count, maxMemory: 1_000_000, maxPixels: 100,
            maxAge: maxAge, download: { _ in await server.get() })
    }

    @Test("a new picture replaces the oldest one when the buffer is full")
    func replacesOldest() async {
        await withDirectory { directory in
            let store = makeStore(directory, capacity: 2)
            for name in ["a", "b", "c"] { _ = await store.load(url(name)) }
            #expect(!store.isOnDisk(url("a")))
            #expect(store.isOnDisk(url("b")))
            #expect(store.isOnDisk(url("c")))
        }
    }

    @Test("a picture that was used again after a relaunch outlives an unused one")
    func keepsUsed() async {
        await withDirectory { directory in
            let earlier = makeStore(directory, capacity: 2)
            for name in ["a", "b"] { _ = await earlier.load(url(name)) }
            let store = makeStore(directory, capacity: 2)
            #expect(store.image(for: url("a")) != nil)
            _ = await store.load(url("c"))
            #expect(store.isOnDisk(url("a")))
            #expect(!store.isOnDisk(url("b")))
        }
    }

    @Test("the limit also applies to files from an earlier launch")
    func limitsEarlierFiles() async {
        await withDirectory { directory in
            let earlier = makeStore(directory, capacity: 3)
            for name in ["a", "b", "c"] { _ = await earlier.load(url(name)) }
            let store = makeStore(directory, capacity: 1)
            #expect(["a", "b", "c"].filter { store.isOnDisk(url($0)) }.count == 1)
        }
    }

    @Test("a saved picture is not downloaded again after a relaunch")
    func downloadsOnce() async {
        await withDirectory { directory in
            let server = Server(.data(Self.png))
            #expect(await makeStore(directory, capacity: 2, server: server).load(url("a")) != nil)
            #expect(await makeStore(directory, capacity: 2, server: server).load(url("a")) != nil)
            #expect(await server.requests == 1)
        }
    }

    @Test("an old picture is downloaded again, and kept if that fails")
    func refreshesOld() async {
        await withDirectory { directory in
            let server = Server(.data(Self.png))
            _ = await makeStore(directory, capacity: 2, maxAge: 0, server: server).load(url("a"))
            await server.respond(with: .failed)
            #expect(await makeStore(directory, capacity: 2, maxAge: 0, server: server).load(url("a")) != nil)
            #expect(await server.requests == 2)
        }
    }

    @Test("a picture the server does not have is asked for once, a failed one again")
    func remembersMissing() async {
        await withDirectory { directory in
            let server = Server(.failed)
            let store = makeStore(directory, capacity: 2, server: server)
            #expect(await store.load(url("a")) == nil)
            await server.respond(with: .missing)
            #expect(await store.load(url("a")) == nil)
            #expect(await store.load(url("a")) == nil)
            #expect(await server.requests == 2)
        }
    }

    @Test("lowering the limit deletes pictures right away, and clearing deletes all")
    func limitAndClear() async {
        await withDirectory { directory in
            let store = makeStore(directory, capacity: 3)
            for name in ["a", "b", "c"] { _ = await store.load(url(name)) }
            #expect(store.bytesOnDisk == 3 * Self.png.count)
            store.maxBytes = Self.png.count
            #expect(!store.isOnDisk(url("b")))
            #expect(store.isOnDisk(url("c")))
            store.clear()
            #expect(store.bytesOnDisk == 0)
            #expect(!store.isOnDisk(url("c")))
            #expect(store.imageInMemory(url("c")) == nil)
        }
    }
}
