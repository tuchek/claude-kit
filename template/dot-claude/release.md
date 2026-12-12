# /release steps for this project

The user-level `/release` skill runs the steps and reads this file first. Each section belongs to the step its heading names, and a step with no section here does not apply.

## Version (step 1)

[kit: slot release.version]

## TODO gate (step 2)

```bash
grep -rn "TODO(0)\|TODO(1)" {{SRC_DIR}}/ {{TEST_DIR}}/
```

## Audit (step 4)

[kit: slot release.audit]

## Distribution (step 8)

[kit: slot release.distribution]
