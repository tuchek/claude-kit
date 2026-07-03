---
description: SwiftUI view conventions and confirmed gotchas
globs:
  - "**/*View.swift"
---

# SwiftUI View Rules

## Type-Check Performance
- Complex `body` with many modifiers hits the 100ms type-check limit — extract into helper `@ViewBuilder` computed properties
- Example: `PlacesView.body` had 7 chained modifiers on a `Group` — extracted `contentSwitch`, `emptyState`, `placesScrollView()`
- 5+ chained `.onChange` modifiers on one expression also hits the limit — extract into a private `ViewModifier` struct
- Example: `MainTabView` had 5 path-persistence onChange handlers — extracted `PathPersistenceModifier`

## Shimmer Loading
- TimelineView-based shimmer is more performant than phaseAnimator
- Multiple `.shimmer()` calls create independent TimelineViews — apply once to the outer container, not each row

## Color Caching
- `Color(UIColor { traitCollection in ... })` allocates on every access
- In computed properties called per-render (like `category.themeColor`), this causes hundreds of allocations per frame
- Cache in a `static let` dictionary so each Color is created once at app launch

## API Gotchas
- `.foregroundStyle(.accent)` does NOT exist — use `.foregroundStyle(.tint)`
- `Font.system(size:).relativeTo()` does NOT exist — use semantic text styles (`.largeTitle`, `.title`, `.body`, etc.)
- `MapCameraPosition` requires `import SwiftUI`, not just `import MapKit`
- `SwiftUI.Tab` conflicts with any enum named `Tab` — use `AppTab` for our enum
- GeometryReader in HeroHeader: use `.frame(height:)` on the container, not unbounded
- `HeroHeaderView` subtitle is `LocalizedStringKey` — pass `displayName` directly, don't use `Mirror(reflecting:)`
- CityPickerView dismiss: use `dismiss()` in child, don't also add `onChange` in parent to set binding false

## Asset Symbols
- Xcode auto-generates `Color.colorName` extensions from named colorsets in xcassets
- Do NOT manually define `extension Color { static let colorName = Color("colorName") }` — conflicts with `GeneratedAssetSymbols.swift`

## Observable Isolation in Lists
- When an `@Observable` manager (e.g. `FollowManager`) is read inside a `ForEach`, any mutation invalidates ALL rows
- Fix: extract a private wrapper subview (e.g. `FollowAwarePlaceRow`) that reads the manager in its own `body` — only the affected row re-renders
- Pattern used in `PlacesView` with `FollowAwarePlaceRow` and `FollowAwareFeaturedCard`

## DateFormatter Caching
- Never allocate `DateFormatter()` inside code called from view body (directly or indirectly)
- Cache as `static let` — DateFormatter is thread-safe for reading once configured
- Example: `OpenStatus.hoursFormatter` is a `static let` used by `place.openStatus()`

## Paging Carousel Inside ScrollView
- `TabView(.page)` inside a vertical `ScrollView` causes gesture conflicts — swipe rolls back, needs double-swipe
- Fix: use `ScrollView(.horizontal)` + `.scrollTargetBehavior(.viewAligned)` + `.scrollPosition(id:)` instead of `TabView(.page)`
- Track current page via bound ID, derive page index with `firstIndex(of:)` for indicators
- `.containerRelativeFrame(.horizontal)` works correctly inside horizontal ScrollView (unlike inside TabView)
- Overlays in a ZStack still need `.allowsHitTesting(false)` on non-interactive layers

## navigationDestination with 7+ Cases
- `@ViewBuilder` switch with 7+ cases in `navigationDestination(for:)` creates deeply nested `_ConditionalContent` types
- Causes `EXC_BAD_ACCESS` crash in `ParameterizedLazyView.body.getter` when tapping any NavigationLink
- Fix: return `AnyView` instead of `some View` — type erasure prevents the nested generic explosion
- This is a confirmed SwiftUI internal limitation — do NOT revert to `@ViewBuilder`

## Localization
- Never use `String(localized:)` in SwiftUI initializers — use bare string literals: `Text("key")`, `Label("key", systemImage:)`, `Button("key")`, `.navigationTitle("key")`, etc.
- Custom view components should accept `LocalizedStringKey` for user-facing text params
- When a view stores a localized string in a `String` variable: use `String(localized: "key", bundle: .localized)`
- `.environment(\.locale)` handles view-layer strings; `Bundle.localized` handles model-layer strings
- Model/ViewModel/utility code always uses `String(localized: "key", bundle: .localized)`

## Adaptive Sizing
- Never hardcode view dimensions (e.g., `200x140`, `160x120`) — use relative/adaptive sizing for all devices and Dynamic Type sizes
- Use `containerRelativeFrame`, `GeometryReader` with ratios, `ViewThatFits`, and semantic spacing tokens
- No `DynamicTypeSize...xxxLarge` caps unless there's a proven layout-breaking reason documented with a TODO

## Auditor False Positives
- Auditors suggest `[weak self]` in Task closures inside SwiftUI struct views — structs have no reference semantics, ignore this
- Auditors recommend `Font.system(size:).relativeTo()` — it doesn't exist, use semantic text styles
- Always verify audit recommendations before implementing
