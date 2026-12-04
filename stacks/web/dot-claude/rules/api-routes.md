---
paths:
  - "app/api/**/*.ts"
---

# API Route Rules

[kit: this file assumes Supabase auth and Zod validation; reword or delete the lines that do not match this project]

## Structure
- Use Route Handlers (`route.ts`) in `app/api/`: never Pages API routes (`pages/api/`)
- Export named functions matching HTTP methods: `GET`, `POST`, `PUT`, `DELETE`
- Always return `NextResponse.json()` with appropriate status codes

## Auth
- Create the Supabase server client per request: never reuse it across requests
- Check auth via `supabase.auth.getUser()` before any write operation
- Return 401 for unauthenticated, 403 for unauthorized

## Validation
- Validate request body with Zod schemas
- Return 400 with structured error messages for invalid input
- Never trust client-sent IDs for authorization: always verify ownership via RLS or explicit checks

## Error Handling
- Wrap handler body in try/catch
- Return structured error responses: `{ error: string, details?: unknown }`
- Log server errors, return generic message to client
- Use appropriate HTTP status codes (400, 401, 403, 404, 500)
