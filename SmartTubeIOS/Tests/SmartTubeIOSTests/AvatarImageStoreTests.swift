import Foundation
import Testing

@testable import SmartTubeIOS

@MainActor
@Suite("AvatarImageStore")
struct AvatarImageStoreTests {

    private func url(_ name: String) -> URL { URL(string: "https://example.com/\(name)")! }

    private func withDirectory(_ body: (URL) -> Void) {
        let directory = FileManager.default.temporaryDirectory.appending(path: "AvatarImageStoreTests-\(UUID())")
        body(directory)
        try? FileManager.default.removeItem(at: directory)
    }

    @Test("a new picture replaces the oldest one when the buffer is full")
    func replacesOldest() {
        withDirectory { directory in
            let store = AvatarImageStore(directory: directory, maxBytes: 200)
            for name in ["a", "b", "c"] { store.save(Data(count: 100), for: url(name)) }
            #expect(!store.isOnDisk(url("a")))
            #expect(store.isOnDisk(url("b")))
            #expect(store.isOnDisk(url("c")))
        }
    }

    @Test("a picture that was used again outlives an unused one")
    func keepsUsed() {
        withDirectory { directory in
            let store = AvatarImageStore(directory: directory, maxBytes: 200)
            store.save(Data(count: 100), for: url("a"))
            store.save(Data(count: 100), for: url("b"))
            _ = store.image(for: url("a"))
            store.save(Data(count: 100), for: url("c"))
            #expect(store.isOnDisk(url("a")))
            #expect(!store.isOnDisk(url("b")))
        }
    }

    @Test("the limit also applies to files from an earlier launch")
    func limitsEarlierFiles() {
        withDirectory { directory in
            let earlier = AvatarImageStore(directory: directory, maxBytes: 300)
            for name in ["a", "b", "c"] { earlier.save(Data(count: 100), for: url(name)) }
            let store = AvatarImageStore(directory: directory, maxBytes: 100)
            #expect(["a", "b", "c"].filter { store.isOnDisk(url($0)) }.count == 1)
        }
    }
}
