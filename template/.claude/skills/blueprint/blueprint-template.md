# Blueprint: <Feature Display Name>

> <One-line description of what this feature does>

**Module**: <parent module> (e.g., Places, Events, Map, Settings, Shared)
**Status**: Implemented (iOS) | Backend: Mock Data
**Dependencies**: <list of other blueprints this depends on>

---

## Overview

<2-3 sentences explaining the feature's purpose, user value, and how it fits into the app>

## Data Models

<Platform-agnostic schema. Use this format for each model:>

### `ModelName`

| Field | Type | Constraints | Notes |
|-------|------|-------------|-------|
| id | UUID | PK | |
| name | String | required, max 200 | |
| ... | ... | ... | ... |

**Relationships:**
- <describe relationships to other models>

**Enums:**
- `EnumName`: case1, case2, case3 — <what it represents>

## API Surface

<What the backend needs to provide. Map each service protocol method to a backend operation:>

| Operation | Method | Params | Returns | Notes |
|-----------|--------|--------|---------|-------|
| List places | GET | cityId, category? | [Place] | Paginated, sorted by name |
| ... | ... | ... | ... | ... |

**Filters & Sorting:**
- <describe any filtering/sorting the backend must support>

**Computed fields (backend vs client):**
- <list fields that could be computed server-side vs must be client-side>

## Business Logic

<Platform-agnostic rules that MUST be identical on iOS and Android:>

### <Logic Group Name>
- <Rule 1>
- <Rule 2>
- <Algorithm description if complex>

## UI Flows

<Describe user-facing flows. Keep platform-agnostic (describe WHAT, not HOW):>

### <Flow Name>
1. User does X
2. App shows Y
3. User taps Z
4. App navigates to / updates / shows...

**Entry points:** <how the user reaches this feature>

## State Management

| State | Type | Storage | Scope | Notes |
|-------|------|---------|-------|-------|
| selectedCategory | Enum? | Memory | Session | Resets on tab switch |
| followedPlaceIds | Set<ID> | Persistent | User | Syncs to backend |
| ... | ... | ... | ... | ... |

## Auth & Permissions

| Action | Auth Required | Role | Notes |
|--------|--------------|------|-------|
| View places | No | Any | Public data |
| Follow a venue | Yes | User | Writes to user's follow list |
| ... | ... | ... | ... |

**RLS implications:**
- <describe row-level security rules needed>

## Offline Behavior

| Aspect | Behavior | Notes |
|--------|----------|-------|
| Data availability | Cached / Network-only / Local-first | |
| Write operations | Queued / Blocked / Local-only | |
| Sync strategy | On-launch / Realtime / Manual | |

## Real-time Requirements

| Data | Real-time? | Mechanism | Notes |
|------|-----------|-----------|-------|
| Place list | No | Fetch on load | Static content |
| Open status | Yes | Client-side timer | Computed from hours |
| ... | ... | ... | ... |

## Edge Cases & Error Handling

- <Edge case 1: what happens, how it's handled>
- <Edge case 2>
- <Error scenario: network failure, empty data, etc.>

## Dependencies

| Dependency | Blueprint | Required? | Notes |
|------------|-----------|-----------|-------|
| LocationManager | `shared-location` | Optional | For distance sorting |
| FollowManager | `places-follow` | Optional | Heart icon on rows |
| ... | ... | ... | ... |

## Localization

**Key count:** <N strings>
**Notable keys:**
- <list any strings with pluralization, interpolation, or special formatting>

---

*Generated from iOS implementation. Last updated: <date>*
