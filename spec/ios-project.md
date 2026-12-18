# iOS Project Requirements

This document defines the requirements for building a deployable native Swift iOS application from the LiftMark spec.

## Xcode Project Structure

The iOS app MUST be a proper Xcode project (`.xcodeproj`), NOT a Swift Package Manager package. SPM packages cannot:
- Run on iOS simulators as apps
- Host UI test targets (XCUITest)
- Be submitted to App Store Connect
- Include app-level configuration (entitlements, capabilities, Info.plist)

### Required Targets

| Target | Type | Purpose |
|--------|------|---------|
| **LiftMark** | iOS Application | Main app target |
| **LiftMarkTests** | Unit Test Bundle | XCTest unit tests (parser, repositories, services) |
| **LiftMarkUITests** | UI Test Bundle | XCUITest E2E tests driven by YAML spec |

### Bundle Configuration

- **Bundle Identifier**: `com.liftmark.app` (or team-specific equivalent)
- **Minimum Deployment Target**: iOS 26.0
- **Device Family**: iPhone (primary), iPad (supported)
- **Supported Orientations**: Portrait (iPhone), All (iPad)
- **Swift Language Version**: 6.0+

### Info.plist Required Keys

| Key | Value | Reason |
|-----|-------|--------|
| `NSHealthShareUsageDescription` | "LiftMark reads your workout history to track progress." | HealthKit read access |
| `NSHealthUpdateUsageDescription` | "LiftMark saves your completed workouts to Apple Health." | HealthKit write access |
| `CFBundleURLTypes` | `liftmark://` scheme | Deep link / share target import |
| `NSSupportsLiveActivities` | `YES` | Live Activities support |
| `UIBackgroundModes` | `processing` | Background task for sync |
| `ITSAppUsesNonExemptEncryption` | `NO` | App only uses standard HTTPS (exempt); avoids export compliance prompt on each App Store submission |

### Entitlements

| Entitlement | Reason |
|-------------|--------|
| `com.apple.developer.healthkit` | HealthKit integration |
| `com.apple.developer.healthkit.background-delivery` | Background health data |
| `com.apple.developer.icloud-container-identifiers` | CloudKit sync |
| `com.apple.developer.icloud-services` | CloudKit |
| `com.apple.security.application-groups` | Shared container for Live Activities widget |

### Capabilities

The Xcode project must enable these capabilities:
- **HealthKit** — Read/write workout data
- **iCloud** — CloudKit container for sync
- **Push Notifications** — CloudKit change notifications
- **Background Modes** — Background processing, Remote notifications
- **App Groups** — Shared data between app and Live Activity widget

## Dependencies

Third-party dependencies should be managed via **Swift Package Manager** (integrated into the Xcode project, not a standalone Package.swift).

| Dependency | Version | Purpose |
|------------|---------|---------|
| [GRDB.swift](https://github.com/groue/GRDB.swift) | 7.10+ | SQLite database (canonical schema from [`data/database-schema.md`](data/database-schema.md)). Required features: `DatabaseMigrator` (orchestration of the GRDB migration system — see [`services/migrator.md`](services/migrator.md)) and `DatabaseReader.backup(to:)` (SQLite Online Backup API, used for the pre-upgrade backup — see [`services/backup.md`](services/backup.md)). The authoritative `Package.resolved` is `mobile-apps/ios/LiftMark.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved` (currently `7.10.0`); the root-level `mobile-apps/ios/Package.resolved` is a stale leftover from a pre-`.xcodeproj` layout and will be removed in a follow-up PR. |

All other functionality uses Apple frameworks:
- **SwiftUI** — UI
- **HealthKit** — Apple Health integration
- **ActivityKit** — Live Activities
- **CloudKit** — iCloud sync
- **AVFoundation** — Audio playback
- **Security** — Keychain for API key storage
- **Charts** — Exercise history charts (iOS 16+)

## Live Activity Widget Extension

Live Activities require a **Widget Extension** target:

| Target | Type | Purpose |
|--------|------|---------|
| **LiftMarkWidgets** | Widget Extension | Live Activity UI for active workouts |

The widget extension must:
- Define `ActivityAttributes` matching the `LiveActivityService` data model
- Provide lock screen and Dynamic Island UI
- Share data with main app via App Group container
- Minimum deployment: iOS 26.0

## App Store Deployment

### Signing

- Requires Apple Developer Program membership
- Automatic signing recommended for development
- Distribution provisioning profile for App Store / TestFlight

### Asset Requirements

| Asset | Specification | Source |
|-------|--------------|--------|
| App Icon | 1024x1024 single-size icon (Xcode 15+ auto-generates all sizes) | `assets/icon.png` |
| Launch Screen | SwiftUI launch screen or LaunchScreen.storyboard | — |
| Screenshots | Required for App Store listing (6.7", 6.5", 5.5" iPhones; 12.9" iPad) | — |

**Durable asset sources**: The `assets/` directory at the repo root contains the canonical image and sound assets. When regenerating the iOS project, these must be copied into `Assets.xcassets` and `Resources/` respectively:

| Source | Destination | Notes |
|--------|-------------|-------|
| `assets/icon.png` | `Assets.xcassets/AppIcon.appiconset/` | 1024x1024, no alpha channel |
| `assets/sounds/` | `Resources/Sounds/` | Timer audio files |

### Build Settings

| Setting | Value |
|---------|-------|
| `SWIFT_VERSION` | 6.0 |
| `IPHONEOS_DEPLOYMENT_TARGET` | 26.0 |
| `ENABLE_BITCODE` | NO (deprecated) |
| `SWIFT_STRICT_CONCURRENCY` | Complete (recommended) |

## Testing

### Unit Tests (LiftMarkTests)

Run via Xcode or command line:
```bash
xcodebuild test \
  -project LiftMark.xcodeproj \
  -scheme LiftMark \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:LiftMarkTests
```

### UI Tests (LiftMarkUITests)

The UI test target reads YAML scenario files from `e2e-spec/scenarios/` and executes them via the XCUITest runner (see `e2e-spec/runners/xcuitest/`).

```bash
xcodebuild test \
  -project LiftMark.xcodeproj \
  -scheme LiftMark \
  -destination 'platform=iOS Simulator,name=iPhone 16' \
  -only-testing:LiftMarkUITests
```

The YAML scenario files and fixtures must be included in the UI test bundle's resources (via "Copy Bundle Resources" build phase or resource references in the project).

Between tests the suite never relies on XCTest's `terminate()` (nor the implicit
terminate inside `launch()`), which stalls and records a spurious
"Failed to terminate" failure on slow simulators. Instead each test's `tearDown`
posts the Darwin notification `com.eff3.liftmark.native-ios.uitest.kill`, which
a Debug build of the app answers with `_exit(0)`. See "Process teardown between
tests (kill switch)" in `e2e-spec/runners/xcuitest/README.md`.

### Build Validation

Before any release:
1. `xcodebuild build` succeeds with 0 errors and 0 warnings
2. All unit tests pass
3. All UI tests pass (YAML scenarios execute successfully)
4. No analyzer warnings (`xcodebuild analyze`)

## Project File Organization

The Xcode project should mirror the filesystem layout:

```
mobile-apps/ios/
  LiftMark.xcodeproj/
  LiftMark/
    App/                    -- @main entry, ContentView
    Models/                 -- Data types
    Views/                  -- All SwiftUI views (grouped by feature)
    Database/               -- GRDB layer
    Services/               -- Business logic
    Stores/                 -- @Observable state
    Navigation/             -- Routing
    Theme/                  -- Visual constants
    Utils/                  -- Helpers
    Resources/
      Assets.xcassets       -- App icon, colors, images
      Sounds/               -- Audio files for timers
  LiftMarkTests/            -- Unit tests
  LiftMarkUITests/          -- E2E tests (YAML runner)
  LiftMarkWidgets/          -- Live Activity widget extension
```

Groups in the Xcode project should use folder references (blue folders) to stay in sync with the filesystem, not virtual groups.
