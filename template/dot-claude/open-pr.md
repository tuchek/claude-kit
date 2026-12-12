# /open-pr steps for this project

The user-level `/open-pr` skill runs the steps and reads this file first. Each section belongs to the step its heading names, and a step with no section here does not apply. [kit: say here what this project's steps add or drop, or delete this marker: an argument a step takes (iOS: "Argument: `--sim` adds a simulator run (step 6c)."), and each step that has no section here ("There is no step 5, because this project has no localization.").]

## Preflight (step 1)

- **Backend check** [kit: delete this bullet unless there is a companion backend repo at {{BACKEND_REPO}}]: if [kit: the paths in this repo whose change means a schema change, such as the live service layer or the generated database types] changed, verify the matching migration exists in `{{BACKEND_REPO}}/supabase/migrations/` and that `supabase migration list --remote`, run from that repo, shows it applied (without `--remote`, Supabase CLI 3 reads a local stack, not the hosted project). If not, stop and report: client code must not ship ahead of the schema.
[kit: slot open-pr.preflight]

## Lint (step 2)

[kit: slot open-pr.lint]

## Build (step 3)

[kit: slot open-pr.build]

## Test (step 4)

[kit: slot open-pr.test]

## Localization (step 5)

[kit: slot open-pr.localization]

## Reviews (step 6b)

[kit: slot open-pr.reviews]

## Docs (step 8)

[kit: adapt the doc paths and triggers in the table below to this project]

| Change | Update |
|---|---|
[kit: slot open-pr.docs]

## Verification (step 9)

[kit: slot open-pr.verification]
