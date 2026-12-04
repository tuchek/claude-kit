# Edge Function Rules

## Runtime
- Deno/TypeScript, deployed via `supabase functions deploy <name>`
- Each function is a directory under `supabase/functions/<name>/index.ts`
- Deploy after committing: `/open-pr` step 1 counts a deploy older than the function's last commit as missing

## Secrets
- Managed via Supabase Dashboard (Settings → Edge Functions → Secrets)
- Never commit secrets: use `Deno.env.get()` at runtime
- Standard env vars: `SUPABASE_URL`, `SUPABASE_SERVICE_ROLE_KEY`

## Auth
- Validate Authorization header when the function requires auth
- Use service_role key only for admin operations (e.g., reading every user's push tokens)

## Response Format
- Always return JSON with `content-type: application/json`
- Return structured errors: `{ "error": "message" }` with appropriate HTTP status
- Use `new Response(JSON.stringify(data), { headers: { "Content-Type": "application/json" } })`
