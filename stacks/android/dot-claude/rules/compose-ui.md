---
paths:
  - "**/src/main/**/*.kt"
---

# Compose UI Rules

## Naming and ktlint
- A PascalCase `@Composable` function passes ktlint's `standard:function-naming` only when `.editorconfig` sets `ktlint_function_naming_ignore_when_annotated_with = Composable`. When the hook reports that rule on a Composable, check `.editorconfig` first, and never add `@Suppress("ktlint:standard:function-naming")`

## Strings
- User-visible text is never a string literal in a Composable. It goes in `app/src/main/res/values/strings.xml` (translations in `values-<qualifier>/` folders) and is read with `stringResource(R.string.<name>)`

Lessons are appended here as they emerge, as short, pattern-shaped entries.
