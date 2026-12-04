---
paths:
  - "**/src/test/**/*.kt"
  - "**/src/androidTest/**/*.kt"
---

# Testing Rules

## Where tests live
- Local unit tests: `src/test/` of the module. Run `./gradlew testDebugUnitTest`, or one test with `./gradlew testDebugUnitTest --tests <filter>`
- Instrumented tests: `src/androidTest/` of the module. Run `./gradlew connectedDebugAndroidTest`, which needs a device or emulator and a 600000 ms timeout. `.claude/test-commands` has no filter line for it
- With product flavors the task names carry the flavor (`assembleDemoDebug`): take them from `./gradlew tasks --all`

## Libraries
- [kit: name the unit-test library and the instrumented-test runner from the test dependencies in `gradle/libs.versions.toml` and the app module's build file, or write "not chosen yet" for an empty repo]

Lessons are appended here as they emerge, as short, pattern-shaped entries.
