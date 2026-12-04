---
name: new-migration
description: Create, validate and apply a Supabase migration (unique timestamp, idempotent SQL, immediate apply, advisor gate). Use for every schema change instead of writing migration SQL by hand.
argument-hint: "[descriptive_name] (snake_case, e.g. add_place_hours)"
user-invocable: true
---

# New Migration Skill

Codifies `.claude/rules/supabase-migrations.md`, including the lesson of a `CREATE TABLE IF NOT EXISTS` that silently skipped a table already in production and left the schema drifting for weeks. Always run this skill: never write a migration freehand.

## Hard Rules (do not violate)

1. **Unique 14-digit timestamp** (`YYYYMMDDHHmmss`). Reusing a prefix silently breaks `supabase migration list`.
2. **Apply immediately** with `supabase db push --remote --yes`. Never leave a `.sql` file unapplied in a PR.
3. **`CREATE TABLE`, not `CREATE TABLE IF NOT EXISTS`** for new tables. The `IF NOT EXISTS` form silently skips a table that already exists with another shape, so the migration counts as applied while the schema differs. Use `IF NOT EXISTS` only for follow-up `ADD COLUMN` / index migrations.
4. **`auth.uid()` directly for uuid columns**: no `lower()` or text cast. Only cast to `::text` when comparing against a TEXT column (a slug key, for one). Storage bucket policies still cast `storage.foldername(name)` to `::uuid` (folder names are text, columns are uuid), see `.claude/rules/supabase-migrations.md`.
5. **Wrap defensive ops in `DO $$ ... $$`** for idempotency on fresh DBs (e.g. `ADD COLUMN IF NOT EXISTS`, `RENAME COLUMN` only if old name exists).
6. **Plan first** if the migration touches **>1 table** or **any RLS policy**. Use plan mode (it owns the plan file), get user approval before writing SQL.
7. **Schema changes only through migration files.** The official `supabase` skill iterates on DDL through `execute_sql` or `supabase db query`, then runs `db pull --local`. This repo has no local database and its linked project is the production one, so that DDL would change production outside the migration history. [kit: confirm both facts with the user. If the repo runs a local Supabase stack, or the linked project is not production, rewrite this rule and step 5 for the real setup.]

## Steps

### 1. Validate Argument

Require `descriptive_name`:
- snake_case only (lowercase letters, digits, underscores)
- starts with a verb when possible (`add_`, `create_`, `drop_`, `rename_`, `backfill_`)
- reject names like `migration1`, `update`, `fix`

If missing or invalid, ask the user for one before proceeding.

### 2. Generate Unique Timestamp

```bash
TS=$(date -u +%Y%m%d%H%M%S)
# Check collision against existing files
EXISTING=$(ls supabase/migrations/ | cut -c1-14 | sort | uniq)
while echo "$EXISTING" | grep -q "^$TS$"; do
  # Increment by one hour per the rules
  # BSD date, as macOS ships it: GNU date has no -j or -v
  TS=$(date -u -j -v +1H -f %Y%m%d%H%M%S "$TS" +%Y%m%d%H%M%S)
done
```

Verify uniqueness one more time before writing:
```bash
ls supabase/migrations/ | cut -c1-14 | sort | uniq -d
# Must output nothing
```

### 3. Triage: Plan Required?

Read the user's intent for the migration. If ANY of these apply, **stop and enter plan mode**:
- Touches >1 table (DDL on multiple tables)
- Adds, modifies, or drops any RLS policy
- Drops a column, table, or constraint
- Renames a column on a table with production data
- Adds a foreign key (verify referential integrity beforehand)

Otherwise (single-table additive change, new index, new policy on a brand-new table), proceed.

### 4. Write the Migration File

Save the advisor baseline first; step 6 compares against it:

```bash
supabase db advisors --remote --type all --level info --output-format json > supabase/.temp/advisors-before.json
jq -e '.results | arrays | length' supabase/.temp/advisors-before.json
```

The check prints the number of findings. No output (exit 4) means the call failed: stop here, before step 5 changes production, because without a baseline step 6 cannot tell what the migration added.

Path: `supabase/migrations/{TS}_{descriptive_name}.sql`

Use this skeleton:

```sql
-- Migration: <descriptive_name>
-- Purpose: <one-line why>
-- Author: <handle>  Date: <YYYY-MM-DD>

BEGIN;

-- For NEW tables: use plain CREATE TABLE (not IF NOT EXISTS).
-- For follow-up changes: use idempotent DO blocks.

-- Example: add a column safely (idempotent)
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM information_schema.columns
    WHERE table_schema = 'public'
      AND table_name = '<table>'
      AND column_name = '<column>'
  ) THEN
    ALTER TABLE public.<table> ADD COLUMN <column> <type>;
  END IF;
END $$;

-- Example: owner-only RLS policy
-- ALTER TABLE public.<table> ENABLE ROW LEVEL SECURITY;
-- CREATE POLICY "<policy_name>"
--   ON public.<table>
--   FOR SELECT
--   USING ((select auth.uid()) = user_id);

COMMIT;
```

Self-check before saving:
- [ ] `CREATE TABLE` (no `IF NOT EXISTS`) for any brand-new table
- [ ] Defensive `DO $$ ... $$` blocks for any operation that must be idempotent
- [ ] Every RLS policy uses `auth.uid()` directly against uuid columns (only `::text` cast when comparing to a TEXT column), wrapped in `(select ...)` (e.g. `(select auth.uid()) = user_id`) so Postgres caches it once per query instead of re-evaluating per row
- [ ] Every new function sets `search_path`, and a SECURITY DEFINER one revokes EXECUTE from `anon` by name unless a signed-out screen calls it: Supabase grants new `public` functions to `anon`, `authenticated` and `service_role` explicitly, so `REVOKE ... FROM PUBLIC` alone leaves them callable
- [ ] Wrapped in `BEGIN; ... COMMIT;` (or split into separate transactions if mixing DDL kinds)
- [ ] No hardcoded UUIDs, role IDs, or env-specific values

### 5. Apply to the Remote

Supabase CLI 3 targets the local stack unless given `--remote`, so every command here that reads or changes the hosted project carries it. Preview first: the dry run must list only this branch's unapplied migrations (the new one, or one `/open-pr` step 1 sent back here). Any other entry is drift: stop and surface it (step 6).

```bash
supabase db push --remote --dry-run
supabase db push --remote --yes
```

If push fails, **do not retry blindly**. Read the error, diagnose, fix the SQL. Common causes:
- Column already exists (forgot `IF NOT EXISTS` in the DO block)
- Constraint name collision
- RLS policy with the same name already present (use `DROP POLICY IF EXISTS` first if intentional)
- "Remote migration versions not found in local migrations directory": another branch's migration is already on the remote, and this branch lacks its file. Base this branch on that one (`.claude/rules/supabase-migrations.md`, Shared Remote Database)

### 6. Verify and Gate on the Advisors

```bash
supabase migration list --remote --output-format json 2>/dev/null \
  | jq -er 'if .error then error("CLI failed: \(.error.code): \(.error.message)")
      else (.migrations | map(select((.local // "") == "" or (.remote // "") == ""))) as $drift
        | if ($drift | length) == 0 then "in sync: \(.target.project_name // .target.kind) \(.target.environment // "")"
          else ($drift[] | "drift: local \((.local | select(. != "")) // "-"), remote \((.remote | select(. != "")) // "-")") end end'
```

It must print `in sync: [kit: the text this command prints after "in sync:" for the linked project, its name and environment. Run the command once in the linked project and copy it; ask the user when the project is not linked yet]`: every local file, the new one included, is applied to the linked project, and the remote holds none the repo lacks. A `CLI failed` error carries the CLI's own error, and no output at all (exit 4) means the CLI printed nothing: run it again without `2>/dev/null` to see why.

If drift is detected, **stop and surface it**: never paper over it with a follow-up migration without flagging.

Then re-run the advisors and list what the migration added:

```bash
supabase db advisors --remote --type all --level info --output-format json > supabase/.temp/advisors-after.json
jq -er --slurpfile b supabase/.temp/advisors-before.json '
  ($b[0].results | map({(.cacheKey): true}) | add) as $old
  | "before: \($b[0].results | group_by(.level) | map("\(length) \(.[0].level)") | join(", "))",
    "after: \(.results | group_by(.level) | map("\(length) \(.[0].level)") | join(", "))",
    (.results[] | select($old[.cacheKey] | not) | "new \(.level) \(.name): \(.detail | gsub("\\\\"; ""))")
' supabase/.temp/advisors-after.json
```

- **A new ERROR or WARN stops the run.** The fix is a follow-up migration through this skill, because the applied file is immutable. The finding stays only if the approved plan chose it, with the plan's reason in the PR body. A SECURITY DEFINER RPC that the plan grants to `authenticated` always raises `authenticated_security_definer_function_executable`, and one granted to `anon` raises `anon_security_definer_function_executable`. Anything else goes to the user before the PR.
- **A new INFO finding** doesn't stop the run, but each one is named in the PR body. A new index shows as `unused_index` until something queries it.

CLI 3.5.0 prints that `db advisors` is planned for deprecation in favor of `supabase issues`: when it goes, this gate and its baseline in step 4 move to that command.

### 7. Sanity-Check the Schema (when relevant)

For column adds/renames, verify with the Supabase MCP (or via dashboard):
```
information_schema.columns where table_name = '<t>'
```

For new RLS policies, check `pg_policies` the same way: the MCP `execute_sql` runs read-only and sees structure only, so a test as a signed-in user goes in the PR's Test Plan.

### 8. Report

Print:
- Path of the new migration file
- Output of `supabase migration list --remote` (last 5 entries)
- Anything that required improvisation (collisions, plan deferral, drift)
- The gate's output, for the PR body's **Advisors** block: the before and after counts, and each new finding with its outcome (fixed in a follow-up migration, kept by the plan and why, or INFO)
- Reminder: the client repos that call what this migration changed need their matching change alongside this PR, because the clients decode the schema as written

## Anti-Patterns (refuse to do these)

- Writing the `.sql` file but skipping `supabase db push --remote` "for the user to run later": always apply.
- Editing a previously-applied migration file. New change → new migration.
- `CREATE TABLE IF NOT EXISTS` on initial table creation.
- RLS using `lower(auth.uid()::text)` casting against a native uuid column: unnecessary, and it can defeat index usage; use `(select auth.uid()) = user_id` directly.
- RLS calling `auth.uid()` / `auth.role()` unwrapped: triggers the `auth_rls_initplan` advisor warning (re-evaluated per row instead of once per query). Always wrap: `(select auth.uid())`.
- Reusing a 14-digit prefix even by one second.
- Bundling >1 unrelated schema change into one migration file.
