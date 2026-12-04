---
description: Testing conventions for Swift Testing framework
globs:
  - "**/Tests/**/*.swift"
---

# Testing Rules

## Framework
- Use **Swift Testing** (`@Test`, `#expect`, `@Suite`) — NOT XCTest
- Primary runner: `swift test` (SPM, no simulator, <1s)
- Fallback runner: `xcodebuild test` (all tests including SwiftUI-only, requires iOS simulator)
- Count tests via source declarations, not `grep passed` (parallel output is unreliable):
  `grep -rE "@Test\s+func|@Test\(\"" PulseTests/ --include="*.swift" | wc -l`

## Dual-Runner Setup (SPM + Xcode)
- `Package.swift` at repo root defines `PulseCore` target with models, services, managers, ViewModels
- Test files use conditional imports: `#if canImport(PulseCore)` for SPM, `#else` for Xcode
- `PageIndicatorTests.swift` is excluded from SPM (tests SwiftUI view) — runs only via xcodebuild
- When adding new test files: use the conditional import pattern, add to SPM unless it needs SwiftUI
- When adding new testable source files: add the path to `Package.swift` `sources:` array

## Actor Isolation
- Adding `@MainActor` to ViewModels requires `@MainActor` on test suites too
- All test structs testing `@MainActor` ViewModels must be `@MainActor @Suite`

## Imports
- `CLLocationCoordinate2D` properties need `import CoreLocation` in test targets — not auto-imported from MapKit
- Use conditional import pattern for all test files (except SwiftUI-only tests):
  ```swift
  #if canImport(PulseCore)
  @testable import PulseCore
  #else
  @testable import Pulse
  #endif
  ```

## Mock Isolation
- Use `UUID().uuidString`-scoped `UserDefaults` suites in tests to avoid shared state between test runs
- Example: `UserDefaults(suiteName: "test-\(UUID().uuidString)")!`

## Auditor False Positives
- Auditors suggest `[weak self]` in Task closures inside struct test bodies — false positive, `[weak self]` only applies to classes
