---
paths:
  - "**/*.tsx"
---

# Component Rules

[kit: this file assumes the Next.js App Router, Tailwind and React Query; delete the lines that do not match this project]

## Server vs Client
- Default to Server Components: no directive needed
- Add `'use client'` ONLY when the component uses hooks, event handlers, browser APIs, or Context
- Never put `'use client'` on layout or page files unless absolutely necessary: push interactivity to leaf components

## Naming & Structure
- PascalCase for component files: `ProfileCard.tsx`, `SignupForm.tsx`
- One component per file (small helper components in the same file are fine)
- Props defined as interfaces, not type aliases: `interface ProfileCardProps { ... }`
- Export the component as default for pages/layouts, named export for reusable components

## Patterns
- Use `React.Suspense` with fallback for async Server Components
- Prefer composition over prop drilling: pass children or render props
- Keep components focused: if a component handles data fetching AND rendering AND state, split it
- Co-locate related files: `ProfileCard.tsx`, `ProfileCard.test.tsx`

## Anti-patterns
- No `useEffect` for data fetching: use Server Components or React Query
- No `any` types on props: always type props explicitly
- No inline styles: use Tailwind classes
- No barrel exports (`index.ts` re-exporting everything): import directly from the file

## Auditor False Positives
- On Next 16 and later, `next/image`'s `preload` prop is valid. Next 16 added it and deprecated `priority` (`node_modules/next/dist/shared/lib/get-img-props.d.ts`), and the built page emits `<link rel="preload" as="image">` for it. Reviewers that only know older Next call `preload` unknown and ask for `priority`: keep `preload`
