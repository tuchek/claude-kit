---
paths:
  - "**/*.test.ts"
  - "**/*.test.tsx"
---

# Testing Rules

[kit: this file assumes Vitest, Testing Library and Playwright; change the names to this project's runners, or delete the sections for tools it does not use]

## Framework
- Vitest for all tests (unit and component)
- Testing Library (`@testing-library/react`) for component tests
- Co-locate test files with source: `ProfileCard.tsx` → `ProfileCard.test.tsx`

## Conventions
- Describe blocks match the component/function name
- Test names describe behavior, not implementation: "displays the profile name" not "renders h2 tag"
- One assertion per test when practical: multiple related assertions are fine

## Data Mocking
- Mock the data client at the module level, not per-test (with Supabase, `@supabase/ssr`)
- Never hit a real backend in tests: always mock
- Test both success and error paths for data fetching

## Anti-patterns
- No `sleep()` or `setTimeout()` in tests: use `waitFor` from Testing Library
- No snapshot tests for components: test behavior, not markup
- No test IDs unless necessary: prefer accessible queries (role, label, text)

## E2E Tests (Playwright)
- Playwright for E2E tests, Vitest for unit/component tests
- E2E tests live in `e2e/` (not co-located with source)
- File naming: `*.spec.ts` for E2E, `*.test.ts` for unit
- Use `getByRole()` first, `getByTestId()` as last resort
- No `waitForTimeout()`: use web-first assertions
- Use `baseURL` from config, never hardcode URLs
- Page objects in `e2e/pages/` when a page has 5+ locators
