# Feature Spec Template

Copy this template to `agent_docs/features/NNN-name.md` for each feature.

---

# NNN — Feature Name

## Summary
One paragraph: what this feature does and why it matters.

## Size
`small` or `epic`

## Sub-tasks (epic only)
If epic, break into ordered sub-tasks:
1. **Models & Services** — data layer
2. **ViewModel** — business logic
3. **Views** — UI
4. **Integration** — wiring into existing screens
5. **Tests** — unit + UI tests

## Files to Create
- `Path/NewFile.swift` — what it contains

## Files to Modify
- `Path/ExistingFile.swift` — what changes and why

## Implementation Details
Step-by-step instructions detailed enough for cold-start execution.
Include code patterns to follow (reference existing files as examples).

## Data Model
Any new models, enums, or protocol changes.

```swift
// Example model definition
```

## Tests Required
- [ ] Test name — what it verifies
- [ ] Test name — what it verifies

## Acceptance Criteria
- [ ] Criterion 1
- [ ] Criterion 2
- [ ] Criterion 3

## Dependencies
Other features or existing code this depends on.

## Design Notes
Visual behavior, animations, layout decisions.
Reference existing patterns where possible.

## Open Questions
Things that need user input before implementation.
If any exist, resolve them BEFORE starting implementation.
