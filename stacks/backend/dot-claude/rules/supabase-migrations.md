# Supabase Migration Rules

## Unique Timestamps
- Before creating a migration file, run `ls supabase/migrations/ | cut -c1-14 | sort | uniq -d` to check for existing timestamps
- Never reuse a timestamp: each migration must have a unique 14-digit prefix (YYYYMMDDHHmmss). A reused prefix silently breaks `supabase migration list`
- If a timestamp is taken, increment the hour (e.g., 090000 → 100000 → 110000)

## Always Apply
- After creating a migration, apply it with `supabase db push --remote --yes`. Supabase CLI 3 targets the local stack unless given `--remote`, and it changes a hosted project without a prompt only with `--yes`
- Verify with `supabase migration list --remote`: every local file must have a matching remote entry
- Never leave unapplied migrations in a PR

## Shared Remote Database
[kit: confirm that every branch of this repo pushes to one shared remote project, with no Supabase preview branches or per-branch databases. If the project uses them, rewrite this section for that setup]
- Every branch pushes to the same project: there is no per-branch preview database, and `db push` compares `supabase/migrations/` with what the remote has applied
- A second migration branch cut from `{{DEFAULT_BRANCH}}` while the first is still open fails `db push` with "Remote migration versions not found in local migrations directory" once the first is pushed, because it lacks that file. Base the second branch on the first, and open its PR with `--base <first branch>` (`/open-pr` step 9)
- A branch without migrations, cut from `{{DEFAULT_BRANCH}}` while another branch's migration is pushed but unmerged, sees that version as remote-only, so `/open-pr` step 1 reports drift. That is expected when the file is in another open PR of this repo (`gh pr list --state open --json number,files`): name that PR in Verification and go on
- Before merging the base PR with `--delete-branch`, retarget the dependent with `gh pr edit <dependent> --base {{DEFAULT_BRANCH}}`, or GitHub closes it and leaves it conflicting against a deleted base. Squash the dependent with `--subject` and `--body`, because the default squash body repeats the base PR's commits

## Naming Convention
- Format: `{timestamp}_{descriptive_name}.sql`
- Example: `20260407090000_add_place_hours.sql`

## Planning
- A migration that touches more than one table, or changes any RLS policy, requires plan mode before writing SQL
- Audit remote state with `supabase migration list --remote` before planning
- Map every change with exact table and policy names in the plan
- The "straight to PR" threshold from CLAUDE.md does NOT apply to multi-table database changes

## Immutability
- Never edit a previously-applied migration file: new change means new migration
- Use `CREATE TABLE` (not `IF NOT EXISTS`) for brand-new tables: the `IF NOT EXISTS` form silently skips a table that already exists with another shape, so the migration counts as applied while the schema differs
- Use idempotent `DO $$ ... $$` blocks for follow-up changes
- `CREATE OR REPLACE FUNCTION` with a changed argument list creates a second overload and leaves the old one callable: drop the old signature in the same migration. A two-argument version of a function was once added while the one-argument SECURITY DEFINER version stayed executable by anon for months

## Function Grants
- Every new function in `public` gets EXECUTE for `PUBLIC`, and `anon` and `authenticated` inherit it, so `REVOKE … FROM anon, authenticated` alone changes nothing; Supabase also grants those roles explicitly, so `FROM PUBLIC` alone doesn't either. Revoke `FROM PUBLIC, anon, authenticated`, then grant back what a client needs, and confirm with `has_function_privilege('anon', …)`

## RLS
- Use `auth.uid()` directly against `uuid` columns (user ids, ownership columns): no `lower()` or text cast
- Use `auth.uid()::text` only when comparing against TEXT columns (a slug key, for one)
- Storage bucket policies: use a `::uuid` cast on `storage.foldername(name)` when comparing against a `uuid` column (folder names are text, columns are uuid)
- Wrap every `auth.uid()` / `auth.role()` call in a policy in `(select ...)`: `(select auth.uid()) = user_id`, not `auth.uid() = user_id`. Without the wrapper, Postgres re-evaluates the call per row instead of caching it once per query (the `auth_rls_initplan` advisor warning). Applies to `USING` and `WITH CHECK` alike, including nested calls inside `EXISTS (...)` subqueries. See the [Supabase RLS performance docs](https://supabase.com/docs/guides/database/postgres/row-level-security#call-functions-with-select)

## Column Types
[kit: list the column-type facts a fresh session must not guess: which identity and foreign-key columns are native `uuid` and which are TEXT (slug keys, polymorphic reference columns), with table and column names. Example shape: user ids and place ids are `uuid`; `cities.id` is a TEXT slug, so every `city_id` is TEXT; a polymorphic `reference_id` is TEXT because it stores both UUIDs and keys. When every key is `uuid`, write no list, delete this marker and end the next bullet at "columns"]
- New tables: use `uuid` for all ID and foreign-key columns unless the list above says otherwise
- No digit-letter segments in column names that clients read (`count_7d`): a Swift client's `convertFromSnakeCase` turns them into `count7D`, which silently misses the Swift property. Spell them out (`follows_last_7_days`)
