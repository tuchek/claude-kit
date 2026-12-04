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
- Apply migrations with the Supabase CLI from the repo that owns them: `cd {{BACKEND_REPO}} && supabase db push` [kit: when the migrations live in this repo, write `supabase db push` and drop the `cd`]
- Do not use MCP plugin auth flow for migrations

## Security
- NEVER expose the service role key (`SUPABASE_SERVICE_ROLE_KEY`) to the client
- All client-side queries go through RLS: design policies accordingly
- Use environment variables: `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_ANON_KEY` for client, non-public vars for server

## Queries
- Type queries with generated types from `supabase gen types`
- Handle `.error` on every query: Supabase returns `{ data, error }`, not exceptions
- Use `.single()` when expecting exactly one row: it returns 406 if 0 or 2+ rows
