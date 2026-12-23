import Testing

@testable import SmartTubeIOSCore

@Suite("End-of-video action")
struct EndOfVideoActionTests {

    @Test("returns the action that was set", arguments: AppSettings.EndOfVideoAction.allCases)
    func roundTrip(action: AppSettings.EndOfVideoAction) {
        var settings = AppSettings()
        settings.endOfVideoAction = action
        #expect(settings.endOfVideoAction == action)
    }

    @Test("loop wins when older settings have both loop and autoplay on")
    func bothFlagsOn() {
        var settings = AppSettings()
        settings.loopEnabled = true
        settings.autoplayEnabled = true
        #expect(settings.endOfVideoAction == .loop)
    }

    @Test("turning loop off restores the previous choice")
    func loopOffRestoresPreviousChoice() {
        var settings = AppSettings()
        settings.endOfVideoAction = .nothing
        settings.endOfVideoAction = .loop
        settings.loopEnabled = false
        #expect(settings.endOfVideoAction == .nothing)
    }
}
