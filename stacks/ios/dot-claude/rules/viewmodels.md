---
description: ViewModel conventions and actor isolation rules
globs:
  - "**/*ViewModel.swift"
---

# ViewModel Rules

## Pattern
- Always `@Observable @MainActor final class`
- Do NOT add `nonisolated init` — causes Swift 6 warning "main actor-isolated property can't be mutated from nonisolated context"
- All callers (`@State`, `@MainActor` tests) are already on MainActor, so the implicit MainActor init is correct

## Imports
- Domain-layer classes (CityManager, ViewModels) should NOT import MapKit
- Keep UI framework imports (`MapKit`, `SwiftUI`) in views only
- Exception: `MapCameraPosition` requires `import SwiftUI` — if a ViewModel must hold it, add the import (but prefer keeping it in the view)

## Service Boundaries
- Never bypass service boundaries with direct `Model.samples` access — always go through the protocol
- ViewModels receive services via init injection, not by constructing their own

## .task(id:) Pattern
- `.task(id: someSet.count)` is a bug — use `.task(id: someSet)` to detect any content change, not just count changes
