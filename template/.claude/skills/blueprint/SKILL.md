---
name: blueprint
description: Generate platform-agnostic feature blueprints for Supabase + Android replication
user_invocable: true
---

# Blueprint Skill

Generate structured, platform-agnostic feature blueprints by analyzing existing iOS code. Blueprints serve as the source of truth for:
1. **Supabase backend implementation** — schema, RLS, functions, realtime
2. **Android replication** — identical business logic and flows
3. **Feature documentation** — living reference for each sub-feature

## Usage

- `/blueprint <feature-name>` — Generate a single blueprint (e.g., `/blueprint places-follow`)
- `/blueprint --all` — Generate blueprints for ALL features in the registry
- `/blueprint --index` — Regenerate the index file only

## Steps

### 1. Resolve Feature

If a feature name is provided:
- Look up the feature in `agent_docs/blueprints/FEATURE_REGISTRY.md`
- If not found, search the codebase for matching files and ask the user to confirm scope

If `--all` is provided:
- Read `agent_docs/blueprints/FEATURE_REGISTRY.md` for the full feature list
- Process each feature sequentially, generating one blueprint per feature
- Skip features that already have a blueprint file (unless the user says to overwrite)

If `--index` is provided:
- Skip to step 5

### 2. Read Feature Code

For the target feature, read ALL relevant files:
- **Views** — SwiftUI view files
- **ViewModels** — Observable state + logic
- **Models** — Data structures, enums
- **Services** — Protocol + mock implementation
- **Managers** — Cross-cutting state managers
- **Tests** — Unit test files for the feature

Also read:
- `agent_docs/modules/ios-architecture.md` for architectural patterns
- Any related `.claude/rules/` files for gotchas

### 3. Extract & Analyze

From the code, extract:
- **Data models** — Properties, types, relationships, constraints, validation rules
- **API surface** — What data operations the service protocol defines (CRUD, queries, filters)
- **Business logic** — Scoring algorithms, filtering rules, state machines, computed properties
- **UI flows** — Screen transitions, user interactions, gesture handlers
- **State shape** — What's stored, where (memory, UserDefaults, future DB), how it transitions
- **Auth requirements** — What needs login, what's anonymous, what's admin
- **Offline behavior** — Works offline / requires network / cached with TTL
- **Real-time needs** — Needs live updates / static / periodic refresh
- **Edge cases** — Empty states, error handling, boundary conditions
- **Dependencies** — Other features/services this relies on
- **Localization keys** — String keys used (reference String Catalog)

### 4. Generate Blueprint

Write the blueprint to `agent_docs/blueprints/<feature-name>.md` using the exact template in `blueprint-template.md` (in this skill's directory). Read the template file and fill in every section — do not invent a different structure.

**Important rules for blueprint content:**
- Be **platform-agnostic** — describe data and logic, not SwiftUI specifics
- Use generic types (String, Int, UUID, Date, Bool, Float) — not Swift-specific types
- Describe relationships as "has-many", "belongs-to", "many-to-many" — not Swift property wrappers
- For enums, list all cases with their semantic meaning
- For business logic, describe the RULES not the implementation
- Include all computed/derived fields and explain how they're computed
- Call out anything that's currently mock/hardcoded that will need real backend support

### 5. Mark Completed in Registry

After generating a blueprint, update `agent_docs/blueprints/FEATURE_REGISTRY.md` to mark the feature as done:
- Change `### \`feature-name\`` to `### \`feature-name\` ✅`
- This tracks progress when working through features one by one or in `--all` mode
- The ✅ marker is the source of truth for what's been blueprinted

### 6. Update Index

After generating blueprint(s), regenerate `agent_docs/blueprints/README.md`:

```markdown
# Feature Blueprints

Platform-agnostic feature documentation for Supabase backend implementation and Android replication.

## How to Use
- **Backend dev**: Read blueprints to derive Supabase schema, RLS policies, and Edge Functions
- **Android dev**: Read blueprints to replicate business logic and UI flows
- **iOS dev**: Reference blueprints when modifying features to keep docs in sync

## Blueprint Index

### Places
- [places-browse](places-browse.md) — <one-line>
- ...

### Events
- ...

(grouped by module)

## Coverage

| Module | Blueprints | Total Features | Coverage |
|--------|-----------|----------------|----------|
| Places | X | Y | X/Y |
| ... | ... | ... | ... |
```

### 7. Report

Print a summary:
- Which blueprint(s) were generated
- File path(s)
- Registry progress (e.g., "3/53 features blueprinted")
- Any features that need clarification or have ambiguous scope
