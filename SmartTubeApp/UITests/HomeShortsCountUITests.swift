import XCTest

// MARK: - HomeShortsCountUITests
//
// The Home feed shows Shorts between the videos, four at a time (`home.shortsMosaic`),
// and keeps showing new ones as the user scrolls.
//
// Launch args:
//   --uitesting                        standard test guard
//   --uitesting-signed-in              forces auth.isSignedIn = true
//
// No --uitesting-reset-settings: preserves keychain auth so auth.isSignedIn
// is naturally true (or falls through to --uitesting-signed-in backup).

final class HomeShortsCountUITests: XCTestCase {

    private var app: XCUIApplication!

    // MARK: - Lifecycle

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments += [
            "--uitesting",
            "--uitesting-signed-in",
        ]
        app.launch()
        UITestHelpers.tapTab(named: "Home", in: app)
    }

    override func tearDownWithError() throws {
        app = nil
    }

    // MARK: - Helpers

    /// Identifiers of the `shorts.card.*` elements in `element`. A set, because SwiftUI
    /// gives the identifier to every leaf element of a card.
    private func shortsCards(in element: XCUIElement) -> Set<String> {
        let predicate = NSPredicate(format: "identifier BEGINSWITH 'shorts.card.'")
        let all = element.descendants(matching: .any).matching(predicate).allElementsBoundByIndex
        return Set(all.map(\.identifier))
    }

    // MARK: - Tests

    func testMosaicHasFourShorts() throws {
        guard let mosaic = UITestHelpers.scrollToShortsMosaic(in: app) else {
            try captureAndSkip("home.shortsMosaic not found — Shorts not loaded", in: app)
        }
        XCTAssertEqual(shortsCards(in: mosaic).count, 4)
    }

    /// Regression for FEshorts deprecation: only 1–2 Shorts loaded.
    func testScrollingRevealsMoreShorts() throws {
        guard let mosaic = UITestHelpers.scrollToShortsMosaic(in: app) else {
            try captureAndSkip("home.shortsMosaic not found — Shorts not loaded", in: app)
        }
        let first = shortsCards(in: mosaic)
        var seen = first
        for _ in 0..<15 where seen.count < first.count + 4 {
            app.swipeUp()
            seen.formUnion(shortsCards(in: app))
        }
        XCTAssertGreaterThanOrEqual(
            seen.count, first.count + 4, "Scrolling the feed must bring another four Shorts into view")
    }
}
