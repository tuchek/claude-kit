---
description: Service and Manager layer conventions
globs:
  - "**/*Service.swift"
  - "**/*Manager.swift"
  - "**/Mock*.swift"
---

# Service & Manager Rules

## Sendable Conformance
- Stateless mock services (no stored mutable state) can use `Sendable` without `@unchecked` — compiler verifies it
- Stateful mock services (e.g. `MockFollowService` with `UserDefaults`) need `nonisolated(unsafe)` on the stored property — `UserDefaults` is thread-safe but not marked `Sendable`

## Mock Services
- Default arg expressions like `MockService()` inherit global actor isolation
- Add explicit `nonisolated init() {}` to mock service classes (not the `@MainActor` ViewModel class)

## Manager Pattern
- `FollowManager`, `ReportManager` are `@Observable @MainActor` — separate from `AppDependencies`
- Wire shared service instances via init, not separate defaults — e.g. `FollowManager(service: deps.followService)`
- Managers own `@Observable` state; services are stateless protocol implementations

## City-Scoped Services
- Services accept `cityId` parameter — mock services filter samples by it
- Real services will query Supabase with `city_id` filter

## Pagination Pattern
- Protocol methods accept `limit: Int, offset: Int` — live services use `.order().range(from: offset, to: offset + limit - 1)`
- Mock services: filter + sort + `Array(result.dropFirst(offset).prefix(limit))`
- ViewModels: `pageSize = 20`, `currentOffset`, `hasMore`, `isLoadingMore` — match `ExplorerListViewModel` pattern
- `hasMore = page.count >= pageSize` to detect end of data
- Managers needing all data use `limit: 10000, offset: 0` with `TODO(1)` for server-side aggregate migration

## Scale Constraints
- Never assume small-city scale. Design every query for production metro volumes.
- Prefer server-side aggregation (RPC or edge function) over client-side filtering, counting, or ranking. The `limit: 10000, offset: 0` pattern above is a stopgap, not a target. Replace it with a server-side aggregate (TODO(1)).
