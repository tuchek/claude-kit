---
description: App entry point, DI, and routing conventions
globs:
  - "**/PulseApp.swift"
  - "**/AppDependencies.swift"
  - "**/AppRouter.swift"
---

# App Entry & DI Rules

## Dependency Injection
- `AppDependencies` is `@Observable` — required for `@Environment(Type.self)` injection
- `AppContainer` (plain `@MainActor final class`, not `@Observable`) holds all 34 managers as `let` properties
- `PulseApp` owns a single `@State private var container = AppContainer()`
- Adding a new manager: add `let` + construct in `AppContainer.init()`, then `.environment()` in `AppEnvironmentModifier`

## File System Sync
- Project uses `PBXFileSystemSynchronizedRootGroup` — files on disk auto-appear in Xcode
- Do NOT edit pbxproj to add/remove file references — just create/delete files on disk

## Navigation
- `AppRoute` uses ID strings — views fetch full models on arrival via their ViewModel
- `NavigationStack` + `NavigationPath` per tab, centralized via `AppRouter`
