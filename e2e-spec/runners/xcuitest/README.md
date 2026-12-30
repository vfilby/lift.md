# XCUITest Runner

Reads the shared YAML E2E scenario files and executes them as XCUITest tests against the Swift iOS app.

## Files

- **TestSpecRunner.swift** — Loads scenario YAML files, parses them into `TestScenario` models via [Yams](https://github.com/jpsim/Yams), and orchestrates execution via `ActionAdapter`. Embeds a small `YAMLValue` wrapper that preserves the keyed-subscript API used throughout the runner.
- **ActionAdapter.swift** — Maps each YAML action type (`tap`, `waitFor`, `expect`, etc.) to XCUITest API calls.

## Integration

These files are consumed by the XCUITest target at `mobile-apps/ios/LiftMarkUITests/` (via symlinks). To add them to an Xcode project:

1. Add both `.swift` files to the UI test target.
2. Add the Yams SPM package as a **test-target-only** dependency (do not link it from the app target).
3. Ensure the test target can access `e2e-spec/scenarios/` and `e2e-spec/fixtures/` at runtime.
4. Set the `PROJECT_DIR` environment variable in the test scheme, or rely on `#filePath` resolution.

## Timeout scaling (slow runners)

Every wait in `ActionAdapter` is multiplied by `UITestTiming.scale`, read once from the `UITEST_TIMEOUT_SCALE` environment variable in the test-runner process (default `1.0`). On a slow CI host — e.g. an older Intel Mac, where simulator boot, app launch, and animations run 2–3× slower than Apple Silicon — bump it so the suite absorbs the extra latency without loosening timeouts on fast dev machines:

```bash
xcodebuild test -scheme LiftMark -project LiftMark.xcodeproj \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.0' \
  -only-testing:LiftMarkUITests \
  UITEST_TIMEOUT_SCALE=2.5
```

The test-runner process does **not** inherit the host shell's environment (nor `SIMCTL_CHILD_*`), so the value is passed as a build setting on the `xcodebuild` line and expanded into the runner's environment via the test scheme (`project.yml` → `schemes.LiftMark.test.environmentVariables: UITEST_TIMEOUT_SCALE: "$(UITEST_TIMEOUT_SCALE)"`). Unset (e.g. local `make test-ui`) → `1.0`. The runner logs the resolved value at start: `[UITestTiming] UITEST_TIMEOUT_SCALE=2.5 (all UI-test timeouts ×2.5)`.

Note: raising the scale only adds wall-clock on *failures* (and any genuinely slow element) — a passing wait returns as soon as the element appears, so a generous scale is cheap for green runs.

## Process teardown between tests (kill switch)

`XCUIApplication.launch()` terminates any running instance of the app before it
launches a new one, and `terminate()` does the same thing explicitly. Both give
up after roughly a minute if the simulator is slow to report the old process
gone, and record an uncatchable failure against whichever test is launching:

```
Failed to terminate com.eff3.liftmark.native-ios.dev:<pid>: Failed to terminate com.eff3.liftmark.native-ios.dev:0
```

On a loaded CI host this fires right after simulator boot even though the old
process has already exited (nightly 2026-12-18, run 50330004711). The suite
therefore never relies on XCTest to terminate the app between launches:

- **App side (Debug builds only).** `LiftMarkApp` registers for the Darwin
  notification `com.eff3.liftmark.native-ios.uitest.kill` and calls `_exit(0)`
  the moment it arrives, on a background queue so a busy main thread cannot
  delay it. Release builds never register the listener. An abrupt exit is what
  `terminate()` already did (SIGKILL): committed SQLite transactions, Keychain
  items and `UserDefaults` writes all survive it, so scenarios that relaunch
  mid-test see the same persisted state as before.
- **Runner side.** `UITestKill` (in `ActionAdapter.swift`) posts that
  notification and waits for the app to reach `.notRunning`
  (`UITestKill.post(to:timeout:)`). `UITestKill.ensureNotRunning(_:)` wraps
  it for teardown: it is a no-op when the app is not running, activates a
  suspended app first (a suspended process cannot hear the notification), and
  only falls back to XCTest's `terminate()` if the notification did not work.
- **Every UI test class kills the app in `tearDown`**, so the next test's
  `launch()` has nothing to terminate. The in-scenario `newInstance` relaunch
  (`terminateIfRunning`) uses the same path.
- `UITestKillSwitchTests.testKillSwitchExitsAppPromptly` proves the contract:
  launch, post the notification, assert the app exits within the scaled
  timeout, then relaunch. It runs in the Smoke plan so a regression on either
  side is caught on every PR, not only by the nightly.

## Dependencies

YAML parsing is delegated to [Yams](https://github.com/jpsim/Yams) — a libyaml-backed Swift library used by SwiftLint and SourceKitten. It handles the full YAML 1.1 core schema (mappings, sequences, scalars, flow arrays, comments, quoted strings) with battle-tested behavior.

Yams is scoped to the UI test target only; the app binary does not link it.
