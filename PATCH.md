# PATCH: Remove Firebase and Crashlytics

## Objective

Remove the Firebase iOS SDK, Firebase Analytics, Crashlytics, their configuration, and remote diagnostic reporting from every SmartTube target. The immediate result must be that `SmartTube` and `Smart Tube` build without `SmartTubeApp/SmartTubeApp/GoogleService-Info.plist`.

Use no replacement telemetry service. Preserve useful on-device diagnostics through `os.Logger`, and leave YouTube sign-in, InnerTube calls, watch-history tracking, playback, and fallback behavior unchanged.

## Decisions and boundaries

- Replace `CrashlyticsLogger` with an OSLog-only `AppLogger`; do not leave Firebase-backed shims or remote-reporting no-ops in place.
- Remove the analytics/crash-reporting preference and remote diagnostic-report UI. Existing settings JSON containing `disableAnalytics` must still decode without resetting unrelated preferences.
- Remove the Crashlytics-correlation Report ID from Stats for Nerds; retain all other playback diagnostics and the two-finger-dismiss hint.
- Keep historical Firebase/Crashlytics issue references in `CHANGELOG.md`, ADRs/specs, and regression comments when they explain why a fix exists. Update comments that describe current Firebase behavior.
- Keep legacy `GoogleService-Info.plist` ignore/secret-check protections so an old local config cannot be committed accidentally, but make clear that the app no longer consumes it.
- Do not hand-edit `SmartTubeApp/SmartTubeApp.xcodeproj/project.pbxproj`; make project/build-phase changes in Xcode as required by `AGENTS.md`.
- Do not fix unrelated Swift 6, playback, or `HomeView` compiler problems as part of this patch.

## Implementation steps

### 1. Remove package dependencies and Xcode build integration

- [ ] In `SmartTubeIOS/Package.swift`:
  - Remove the `https://github.com/firebase/firebase-ios-sdk` package declaration; use an empty package dependency list.
  - Remove the `FirebaseCrashlytics` product from the `SmartTubeIOS` target, leaving only `SmartTubeIOSCore`.
- [ ] In Xcode, for the **SmartTube** iOS/Catalyst target:
  - Remove `GoogleService-Info.plist` from Copy Bundle Resources and remove its project navigator file reference.
  - Delete the Crashlytics upload/symbolication shell-script phase that invokes `SourcePackages/checkouts/firebase-ios-sdk/Crashlytics/run`.
  - Delete the `Copy Firebase Binary dSYMs` phase.
- [ ] For the **Smart Tube** tvOS target, delete its equivalent Crashlytics `run` script phase. Its Resources phase currently has no plist entry, so do not add or retain one.
- [ ] Delete the obsolete tracked template `SmartTubeApp/SmartTubeApp/GoogleService-Info.plist.example`. Do not create a replacement plist.
- [ ] Regenerate, rather than hand-edit, both lockfiles after the manifest/project changes:
  - `SmartTubeIOS/Package.resolved`
  - `SmartTube.xcworkspace/xcshareddata/swiftpm/Package.resolved`
- [ ] Confirm dependency resolution contains no Firebase pin or Firebase-only transitive pins (`GoogleAppMeasurement`, `GoogleDataTransport`, `GoogleUtilities`, `gRPC`, `nanopb`, `leveldb`, `Promises`, `abseil`, `AppCheck`, `GTMSessionFetcher`, `interop`, or Google Ads conversion).

### 2. Remove startup configuration and the analytics preference

- [ ] In `SmartTubeApp/Sources/AppEntry.swift` and `SmartTubeApp/Smart Tube/Smart_TubeApp.swift`:
  - Remove `FirebaseCore` and `FirebaseCrashlytics` imports.
  - Remove `CrashlyticsLogger.isEnabled` and conditional `FirebaseApp.configure()` calls.
  - Keep the existing `SettingsStore`, PO-token provider, API, and state initialization order; update comments so they describe the remaining composition-root requirements rather than Firebase setup.
- [ ] In `SmartTubeIOS/Sources/SmartTubeIOSCore/AppSettings.swift`, remove `disableAnalytics` from:
  - Stored properties and its Firebase-specific documentation.
  - Default initialization.
  - `CodingKeys`.
  - Custom decoding. Unknown legacy JSON keys are otherwise ignored, so no data migration or settings-version bump is needed.
- [ ] Replace `DisableAnalyticsSettingTests.swift` coverage with a migration test in `AppSettingsMigrationTests.swift`: decode JSON containing both `disableAnalytics` and a non-default unrelated setting, verify the unrelated setting survives, and verify newly encoded settings no longer contain `disableAnalytics`. Delete the obsolete analytics-specific suite.
- [ ] Update `PreferH264ToggleTests.swift` and any other current test comments that claim Firebase prevents headless SPM compilation; do not broaden test scope as part of this cleanup.

### 3. Convert logging and diagnostics to local-only OSLog

- [ ] Rename `SmartTubeIOS/Sources/SmartTubeIOS/Services/CrashlyticsLogger.swift` to `AppLogger.swift`, and rename the type to `AppLogger` everywhere. There is no existing `AppLogger` symbol conflict.
- [ ] Keep `notice`, `error`, and `debug` writing to `os.Logger` with the existing subsystem/categories and public privacy behavior. Remove `isEnabled`, all `Crashlytics.crashlytics()` access, custom keys, breadcrumb forwarding, and `record(error:)`.
- [ ] Replace `recordNonFatal` with a clearly local API such as `logError(_:context:)`. Preserve the NSError domain/code plus supplied context (`video_id`, `stream_url`, retry counts, and similar) in the local error log so removal does not discard useful device-log evidence.
- [ ] Convert static diagnostic helpers as follows:
  - `setVideoContext` / `setIntendedVideo` → local context log methods; update their call sites in player state, navigation, Shorts, and lifecycle code.
  - `recordSlowVideoLoad` → `logSlowVideoLoad`, preserving video ID, elapsed time, stream type, and error details in OSLog.
  - `sendWrongVideoReport` → `logWrongVideo`, retaining the existing local error message and intended/active IDs.
  - Remove `sendAutoPlaybackDiagnostic`; the existing `error.didSet` local error log already carries the playback error and context.
  - Remove `sendDiagnosticReport` together with its Settings button.
  - Remove `sessionReportID`; it has no remaining correlation purpose.
- [ ] Preserve current filtering of transient network errors and known `APIError` cases, but describe it as local log-noise suppression rather than Crashlytics non-fatal suppression. Rename the corresponding helpers/test labels in `IPBlockDetectionTests.swift` without changing the tested rules.
- [ ] Update `ViewModelLogger.swift` comments to describe parity with `AppLogger`; keep the Foundation/core logging boundary unchanged.
- [ ] Update current-behavior comments in playback and Shorts code that mention Crashlytics reports/custom keys. In particular, retain `lastAttemptedStreamURL` and `lastSuccessfulStreamType` for local logs and Stats for Nerds. Do not alter `PlaybackViewModel+Fallback.swift` control flow.

### 4. Remove remote-reporting UI and privacy declarations

- [ ] In `SettingsView.swift`:
  - Remove `reportSent` state.
  - Remove **Disable Analytics & Crash Reporting**, its restart caption, and `settings.disableAnalyticsToggle`.
  - Remove **Send Diagnostic Report** / **Report Sent**, its action and disabled state, and `settings.sendDiagnosticReportButton`.
  - Leave version, GitHub, and Reset All Settings controls unchanged.
- [ ] In `PlaybackViewModel+StatsForNerds.swift` and `PlayerView+AuxViews.swift`:
  - Remove `StatsForNerdsSnapshot.reportID` and both initializer arguments.
  - Remove the Report ID overlay row.
  - Replace the diagnostic-report footer with the existing simple **Two-finger tap to dismiss** hint; keep every other stats row unchanged.
- [ ] Prune only now-unused related entries from `Localizable.xcstrings`: analytics toggle, restart caption, diagnostic-report footer/button/confirmation, and the Quote Report ID overlay hint. Preserve the standalone two-finger-dismiss localization.
- [ ] In `SmartTubeApp/SmartTubeApp/PrivacyInfo.xcprivacy`, remove the `NSPrivacyCollectedDataTypeCrashData` dictionary and leave no collected-data declaration for Firebase/Crashlytics. Keep `NSPrivacyTracking = false`, empty tracking domains, and the UserDefaults accessed-API declaration unchanged. Lint the resulting plist.
- [ ] `PRIVACY_POLICY.md` already states that analytics/telemetry are not used; do not add new data-collection language or a replacement reporting feature.

### 5. Update current documentation and configuration comments

- [ ] In `README.md`, remove Firebase/`GoogleService-Info.plist` from build requirements and setup instructions. Signing should require only the existing team-ID `Secrets.xcconfig` setup. Update the contribution note so it does not imply Firebase configuration is needed.
- [ ] In `docs/architecture.md`, remove the Firebase external-system node and `UI --> Firebase` edge. Do not change the remaining dependency graph.
- [ ] In `.gitignore`, label `GoogleService-Info.plist` as a legacy unused config while retaining the ignore rule. Keep `scripts/check-no-secrets.sh` protection for both that file and `Secrets.xcconfig`.
- [ ] Leave historical `CHANGELOG.md`, `docs/adr/0004-plain-init-injection.md`, and `docs/superpowers/specs/2026-06-11-tos-player-shorts-design.md` entries unchanged as historical records.
- [ ] Review the final diff for stale current-tense references and accidental playback/settings changes. No `AGENTS.md` update is expected because target structure, commands, and coding conventions do not change.

## Verification and acceptance criteria

### Static checks

- [ ] Run `just format`, `just secrets-check`, `just doc-links`, and `just lint`.
- [ ] Run `git diff --check` and lint `PrivacyInfo.xcprivacy` with `plutil`.
- [ ] Verify no executable/build integration remains by searching active source and project files for:
  - `import Firebase`, `FirebaseApp`, `Crashlytics.`, `CrashlyticsLogger`
  - `GoogleService-Info.plist` in target resources/scripts (the intentional ignore/secret-check entries may remain)
  - `disableAnalytics`, `sendDiagnosticReport`, `sessionReportID`, and `reportID`
- [ ] Verify both regenerated `Package.resolved` files contain no Firebase or Firebase-only transitive packages.

### Tests and builds

- [ ] Run `just test-unit-filter AppSettingsMigrationTests` and the affected local logging/filter tests where supported.
- [ ] Run `just build` and `just build-tvos` with no real `GoogleService-Info.plist` present. Both must complete without the missing-build-input error and without fetching Firebase packages.
- [ ] Run `just test-smoke` to check for regressions in startup, Settings, and playback.
- [ ] Run `just ci` before any requested commit. If it reaches the already documented native-macOS `TOSPlayerView` / `TOSPlayerViewModel+WebBridge` unit-test build failure, record it as pre-existing; do not expand this patch into WS4/WS5 repairs.

### Orca simulator smoke check

- [ ] Launch the freshly built iOS app in the attached Orca iPhone simulator without a GoogleService plist and confirm the Home UI appears.
- [ ] Open Settings → About and confirm the analytics toggle and diagnostic-report button are gone, while version/GitHub/reset remain.
- [ ] Open Stats for Nerds during playback and confirm Report ID is gone while the other diagnostics and dismiss hint remain.
- [ ] Inspect device logs to confirm `AppLogger` messages remain available locally and no Firebase initialization/network errors occur.

## Done means

No Firebase SDK products, plist build inputs, Crashlytics script phases, remote diagnostic submission, analytics preference, or crash-data privacy declaration remain; iOS/Catalyst and tvOS build without GoogleService configuration; settings migration and local OSLog diagnostics are preserved; and no unrelated playback behavior changes are included.

## Implementation outcome (2026-11-26)

### Execution notes and additional cleanup

- The Xcode UI was opened for the project edits, but its Build Phases popup did not respond to background or approved foreground automation. The project was instead modified through the structured `Xcodeproj` 1.28.1 API installed under `.build`; `project.pbxproj` was not manually text-edited. The resulting diff contained exactly the intended 67 deletions and no unrelated project changes.
- Dependency resolution deleted both `Package.resolved` files because no remote packages remain. Resolution now reports only the local `SmartTubeIOS` package; there are no empty lockfiles to inspect.
- Removed the remaining `-FIRDebugEnabled` launch argument from `SmartTubeApp/SmartTubeApp.xcodeproj/xcshareddata/xcschemes/SmartTube.xcscheme`.
- Removed the obsolete `!**/GoogleService-Info.plist.example` exception from `.gitignore` after deleting the template, so all legacy GoogleService files remain ignored.
- Removed the stale Settings restart-note reference in `SmartTubeIOS/Sources/SmartTubeIOS/SmartTubeApp.swift`.
- Formatter-only changes outside the Firebase removal were reverted from `AppEntry.swift`, `Smart_TubeApp.swift`, and `AppSettings.swift`; only the intended edits remain in those files.

### Validation completed

- Direct `xcodebuild` iOS/Catalyst build passed with no `GoogleService-Info.plist` and no Firebase package fetches.
- The named Apple TV destination was unavailable, so the tvOS scheme was built successfully with `generic/platform=tvOS Simulator` instead.
- Active source, scheme, and project configuration searches found no Firebase imports/initialization, Crashlytics logger/API use, GoogleService references, or Firebase debug launch arguments.
- The final app was installed and launched on the Orca iPhone 17 simulator. Home appeared, Settings → About showed only Version, GitHub, and Reset All Settings, and simulator logs contained no Firebase/Crashlytics messages.
- Secret scanning, documentation-link checking, `git diff --check`, localization JSON parsing, privacy-manifest plist validation, and scheme XML validation with `xmllint` passed.

### Checks not completed

- `just ci` and SwiftLint did not run because `just` and `swiftlint` are not installed. Available underlying build, formatter, and script checks were used where practical.
- The new `AppSettingsMigrationTests` case was added but not executed. SwiftPM stops first at the documented pre-existing native-macOS `TOSPlayerView` `onWindowReady` and `NSImage.pngData()` errors; the `SmartTubeIOS` Xcode scheme also has no test action.
- `just test-smoke` could not run because the SmartTube scheme has no associated test plan named `Smoke`.
- Stats for Nerds was checked statically for Report ID removal but was not exercised during live playback.
