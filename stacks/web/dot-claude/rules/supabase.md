---
paths:
  - "**/supabase/**/*.ts"
  - "**/lib/supabase*.ts"
  - "**/utils/supabase/**/*.ts"
---

# Supabase Rules

## Client Types
- **Server client** (`createServerClient`): Use in Server Components, Route Handlers, Server Actions, Proxy
- **Browser client** (`createBrowserClient`): Use in Client Components only
- Never import the wrong client type: server client in `'use client'` files will crash

## Auth
- Use `@supabase/ssr` for cookie-based auth: never raw `@supabase/supabase-js` in Next.js
- Call `supabase.auth.getUser()` to verify auth: never trust `getSession()` alone (JWT can be stale)
- Proxy refreshes the session on every request: never skip proxy for auth-protected routes

## Migrations
- Schema changes are made in the repo that owns the migrations, `{{BACKEND_REPO}}`, with its `/new-migration` skill, which applies each one with `supabase db push --remote --yes`: Supabase CLI 3 targets a local stack without `--remote` [kit: when the migrations live in this repo, the backend sheet is installed here too: write "with the `/new-migration` skill" and drop the repo name]
- Do not use MCP plugin auth flow for migrations

## Security
- NEVER expose the service role key (`SUPABASE_SERVICE_ROLE_KEY`) to the client
- All client-side queries go through RLS: design policies accordingly
- Use environment variables: `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` for client, non-public vars for server

## Queries
- Type queries with generated types from `supabase gen types`
- Handle `.error` on every query: Supabase returns `{ data, error }`, not exceptions
- Use `.single()` when expecting exactly one row: it returns 406 if 0 or 2+ rows
