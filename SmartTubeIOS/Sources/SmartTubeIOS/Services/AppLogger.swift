import Foundation
import SmartTubeIOSCore
import os

/// Writes diagnostics to the unified logging system.
public struct AppLogger: Sendable {
    private let logger: Logger
    private let category: String

    init(subsystem: String = appSubsystem, category: String) {
        logger = Logger(subsystem: subsystem, category: category)
        self.category = category
    }

    func notice(_ message: @autoclosure () -> String) {
        let msg = message()
        logger.notice("\(msg, privacy: .public)")
    }

    func error(_ message: @autoclosure () -> String) {
        let msg = message()
        logger.error("\(msg, privacy: .public)")
    }

    func debug(_ message: @autoclosure () -> String) {
        let msg = message()
        logger.debug("\(msg, privacy: .public)")
    }

    /// Logs an error and its diagnostic context locally.
    func logError(_ error: Error, context: [String: String] = [:]) {
        let nsError = error as NSError
        var msg = "[\(category)] \(nsError.domain)(\(nsError.code)): \(nsError.localizedDescription)"
        let details = context.sorted(by: { $0.key < $1.key })
            .map { "\($0.key)=\($0.value)" }
            .joined(separator: " ")
        if !details.isEmpty {
            msg += " — \(details)"
        }
        logger.error("\(msg, privacy: .public)")
    }

    /// Logs the video currently being loaded so subsequent local diagnostics can be correlated.
    static func logVideoContext(id: String, title: String) {
        AppLogger(category: "Player").notice(
            "[VideoContext] active_id=\(id) active_title=\(title.prefix(120))"
        )
    }

    /// Logs the earliest user-intent signal so local diagnostics can distinguish wrong-video loads.
    static func logIntendedVideo(id: String, title: String) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        AppLogger(category: "Player").notice(
            "[VideoContext] intended_id=\(id) intended_title=\(title.prefix(120)) tap_time=\(timestamp)"
        )
    }

    /// Logs a local error when time-to-first-frame exceeds 4 seconds.
    static func logSlowVideoLoad(
        videoId: String,
        elapsedMs: Int,
        streamType: String,
        hasError: Bool,
        errorDescription: String? = nil
    ) {
        var context = [
            "video_id": videoId,
            "elapsed_ms": "\(elapsedMs)",
            "stream_type": streamType,
            "has_error": "\(hasError)",
        ]
        if let errorDescription {
            context["error_description"] = errorDescription
        }
        let error = NSError(
            domain: "SmartTube.SlowLoad",
            code: 4001,
            userInfo: [NSLocalizedDescriptionKey: "Slow video load: \(elapsedMs)ms (\(streamType))"]
        )
        AppLogger(category: "SlowLoad").logError(error, context: context)
    }

    /// Logs a local error when the ready video differs from the intended video.
    static func logWrongVideo(
        intendedId: String,
        intendedTitle: String,
        activeId: String,
        activeTitle: String
    ) {
        let msg =
            "[WrongVideo] intended=\(intendedId) (\(intendedTitle.prefix(60))) active=\(activeId) (\(activeTitle.prefix(60)))"
        Logger(subsystem: appSubsystem, category: "WrongVideo").error("\(msg, privacy: .public)")
    }
}
