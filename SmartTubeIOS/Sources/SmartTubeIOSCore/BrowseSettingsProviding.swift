import Foundation

/// Provides browse-related settings to core view models without depending on the app layer.
@MainActor
public protocol BrowseSettingsProviding: AnyObject {
    var hideMostRelevantSection: Bool { get }
}
