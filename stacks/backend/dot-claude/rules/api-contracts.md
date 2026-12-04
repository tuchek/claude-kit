# API Contract Rules

## When to Update
- When a migration adds, removes, or renames a column, update the corresponding `{{CONTRACTS_DIR}}/*.ts` file in the same PR
- When creating a new table, add it to the appropriate domain file, or create a new file for a new domain

## Conventions
- Field names use `snake_case` (matching Supabase column names)
- Nullable fields use `| null` (not `?`)
- Timestamps are `string` (ISO 8601)
- IDs are `string`
- Array columns are `Type[]`
- JSONB columns are `Record<string, T>` or typed interfaces

## Organization
- One file per domain (places, events, explorers, etc.)
- Do not create a monolithic types file
- New domains get a new file
