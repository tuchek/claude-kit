# Stack: Android

**Unproven.** No project has used this sheet yet. Its commands come from the Android and ktlint docs (Android Gradle Plugin 9.5, ktlint 1.8.0, December 2026), not from a live repo, and the hook was tested against ktlint 1.8.0 only. The first project that uses it should send its corrections back to the kit.

Scope: Kotlin Android apps built with Gradle. The defaults assume a standard single-module app, its module named `app`, with a Jetpack Compose UI; a project with flavors, other modules or no code yet keeps the same shape and fills the `[kit:]` prompts from its build files.

## Detect

Signals, any one:
- `settings.gradle` or `settings.gradle.kts`
- `AndroidManifest.xml`
- `gradle/libs.versions.toml` next to a `gradlew` script

An empty repo has none of these: the user declares it Android, and the installer writes the defaults from Commands without running them (no Gradle wrapper exists yet).

Flavors:

| Flavor | Signal | Effect |
|---|---|---|
| Standard app | one app module, no `productFlavors { }` | the defaults in Commands apply as written |
| Product flavors | `productFlavors { }` in the app module's build file | task names carry the flavor (`assembleDemoDebug`): take the real names from `./gradlew tasks --all` and rewrite the build, test and test-commands lines |
| Other module name | the app module is not `app` | replace `app/` in every path this sheet and its two rule files name (lint report, bundle folder, source folders, `strings.xml`) |
| Compose UI | `androidx.compose` dependencies in the app module's build file or `gradle/libs.versions.toml` | install `rules/compose-ui.md`; an empty repo gets it too, since the pre-plan skills assume Compose |

A repo that also holds `supabase/` matches the backend sheet as well: apply both.

## Commands

Defaults for a standard single-module app, taken from the docs and not run against a project:

| Token | Default |
|---|---|
| `{{BUILD_CMD}}` | `./gradlew assembleDebug` |
| `{{TEST_CMD}}` | `./gradlew testDebugUnitTest` (local unit tests only; the instrumented suite is a separate command, see Test commands) |
| `{{SRC_DIR}}` | `app/src/main` |
| `{{TEST_DIR}}` | `app/src/test app/src/androidTest` (two folders, space separated: the `/release` grep appends `/` to the last one) |

`{{LINT_CMD}}`, the whole-project form of the lines `/open-pr` runs on changed files:

```
git ls-files -- '*.kt' '*.kts' | xargs ktlint --relative
./gradlew lintDebug
```

Add `./gradlew detekt` only when the project applies the detekt plugin (`io.gitlab.arturbosch.detekt`). The ktlint line lists tracked files because bare `ktlint --relative` also lints generated Kotlin under `build/`.

Re-check once the project exists:
- With product flavors, or any task the defaults name that `./gradlew tasks --all` does not list, take the names from that output.
- The module is not `app`: change the paths in `{{SRC_DIR}}`, `{{TEST_DIR}}` and everywhere else this sheet names `app/`.
- A repo with no `gradlew` yet: tell the user the commands are unchecked, and re-check them after the first Gradle sync.

## Tokens

None beyond SETUP's table.

## Files

| Source (in this folder) | Destination | When |
|---|---|---|
| `dot-claude/settings.json` | `.claude/settings.json` | always |
| `dot-claude/rules/compose-ui.md` | `.claude/rules/compose-ui.md` | Compose UI (see Detect) |
| `dot-claude/rules/tests.md` | `.claude/rules/tests.md` | always |

## Test commands

```
./gradlew testDebugUnitTest
./gradlew testDebugUnitTest --tests <filter>
./gradlew connectedDebugAndroidTest   # needs a device or emulator
```

- `<filter>` takes one test class or method name, bare or in single quotes.
- `connectedDebugAndroidTest` has no filter line, needs a connected device or emulator, and the `tests` agent runs it with a 600000 ms timeout. Keep the line only when the project has instrumented tests (`app/src/androidTest/`); an empty repo keeps it, since `rules/tests.md` describes where they go.
- With product flavors the task names change (see Detect).

## MCP

None for this stack: no Android MCP server is verified for this sheet. The core `.mcp.json` entries follow the project's other needs (`supabase` only with a Supabase backend).

## After setup

- **Tools**: `brew install ktlint`, which pulls in `openjdk` as a dependency. The hook stays quiet without it, so a missing install shows up only when `/open-pr` runs ktlint.
- **`.editorconfig`**: ktlint reads it, and every PascalCase `@Composable` function fails `standard:function-naming` without the second line below. Create the file, or merge into the project's:

  ```
  root = true

  [*.{kt,kts}]
  ktlint_function_naming_ignore_when_annotated_with = Composable
  ```

  `ktlint_code_style = android_studio` under `[*.{kt,kts}]` is the alternative to ktlint's default code style: add it only when the existing code is formatted that way. An empty repo keeps the default.
- **SDK in a fresh worktree**: Gradle needs the Android SDK, found through `ANDROID_HOME` (`ANDROID_SDK_ROOT` is deprecated). `local.properties` is ignored by git, so a fresh worktree has none: set `ANDROID_HOME` or copy that file from the main checkout before the first Gradle command there.
- **Pre-plan skills**: after the Android skills plugin is installed and the session restarted, confirm each `android-skills:<name>` in `claude.pre-plan` against the session's skill list. Names were read from each skill's frontmatter in github.com/android/skills (Apache-2.0) on 2026-12-04; correct or drop a row that does not match.
- **Hook, as tested with ktlint 1.8.0 (Homebrew) on 2026-12-04**: `ktlint -F <absolute path>` rewrites the file in place and exits 0 when nothing is left, exits 1 when a violation cannot be corrected and prints it on stdout with "(cannot be auto-corrected)"; it reads the `.editorconfig` above the file whatever the working directory; `--relative` prints paths relative to the working directory; `.kts` files take the same command; one call takes about half a second. The formatter restructures code, not only whitespace: a block body holding one `return` became an expression body. Without `ktlint` on `PATH` the hook exits 0.
- **Hook smoke test** for SETUP's verify step: pipe the hook a path to a scratch `.kt` file inside the repo that holds `fun Bad_Name() {}`; it must exit 2 and print the `standard:function-naming` violation. Delete the file afterwards.

## Slots

`open-pr.localization` is `none` because Android Lint's `MissingTranslation` check, which `./gradlew lintDebug` runs in step 2, covers a string missing from a `values-<qualifier>/` folder. The core then drops the Localization section of `.claude/open-pr.md`, and the installer may name the drop in that file's opening paragraph.

`claude.pre-plan` holds two alternatives, each under a bold label line (`**With the plugin**`, `**Without the plugin**`): keep the text under the one that fits this machine, and drop the other text and both label lines.

### claude.pre-plan

**With the plugin**

Invoke the single most relevant skill before planning, and a second only if the first cross-links to it. They come from Google's official Android skills plugin (github.com/android/skills, Apache-2.0), and a plugin's skills are invoked as `<plugin>:<skill>`.

| Area | Skill |
|------|-------|
| Compose performance: recomposition, dropped frames, UI lag | `android-skills:jetpack-compose-performance` |
| Adaptive UI: tablets, foldables, window sizes, keyboard and mouse | `android-skills:adaptive` |
| Navigation 3: install, migrate, deep links, back stacks, scenes | `android-skills:navigation-3` |
| Test strategy and test infrastructure setup | `android-skills:testing-setup` |
| Edge-to-edge, system bars, IME insets | `android-skills:edge-to-edge` |
| Manifest permissions, runtime permission flows, Services, Receivers, Providers | `android-skills:android-permissions-security` |
| Incoming Intents, exported activities, services and receivers | `android-skills:android-intent-security` |
| Camera work with CameraX | `android-skills:camerax` |
| Porting a feature or app from an iOS or Swift codebase | `android-skills:ios-to-android` |
| Google Play policy and data-safety compliance | `android-skills:play-policy-insights` |
| ANR risks and ANR stack dumps | `android-skills:anr-audit-and-fix` |
| R8 keep rules and app size | `android-skills:r8-analyzer` |
| Upgrading or migrating to Android Gradle Plugin 9 (not Kotlin Multiplatform) | `android-skills:agp-9-upgrade` |

[kit: delete the rows for areas this project will never touch, such as camera work in an app with no camera, and add a row for any other plugin skill the project needs: the plugin also covers Wear, TV, cars, widgets, identity, profiling and on-device AI.]

Install once per machine, in Claude Code: `/plugin marketplace add android/skills`, then `/plugin install android-skills@android-skills`, and restart the session.

**Without the plugin**

None apply; verify APIs with the `docs` agent. Google's Android skills plugin would fill this section: install it in Claude Code with `/plugin marketplace add android/skills`, then `/plugin install android-skills@android-skills`, and take the table from the Android sheet in claude-kit.

### claude.conventions

- **Build entry point**: the Gradle wrapper, `./gradlew`, at the repo root. [kit: write "No product flavors: the task names are the plain ones (`assembleDebug`, `testDebugUnitTest`)", or list this project's product flavors and build types from the app module's build file and say that task names carry the flavor (`assembleDemoDebug`), with the real names from `./gradlew tasks --all`]
- **Modules**: [kit: list the Gradle modules from the `include` lines in `settings.gradle` or `settings.gradle.kts` and name the root package; for an empty repo write "single module `app`"]
- **SDK levels**: [kit: write `minSdk`, `compileSdk` and `targetSdk` from `android { defaultConfig { } }` in the app module's build file or the version catalog; for an empty repo write "not chosen yet"]
- **Dependency injection**: [kit: name the library, or "none", from `gradle/libs.versions.toml` and the build files; "not chosen yet" for an empty repo]
- **Networking**: [kit: name the library, or "none", from `gradle/libs.versions.toml` and the build files; "not chosen yet" for an empty repo]
- **Persistence**: [kit: name the library, or "none", from `gradle/libs.versions.toml` and the build files; "not chosen yet" for an empty repo]
- **Strings**: user-visible text is never a string literal in Kotlin. It lives in `app/src/main/res/values/strings.xml`, with translations in `values-<qualifier>/` folders next to it.
- **TODO annotations**: write them as comments (`// TODO(1): ...`). In Kotlin code `TODO(...)` is the standard-library function that throws `NotImplementedError`.
- **SDK location**: Gradle finds the Android SDK through `ANDROID_HOME` (`ANDROID_SDK_ROOT` is deprecated). `local.properties` is git-ignored, so a fresh git worktree has none: set `ANDROID_HOME` or copy the file from the main checkout before running Gradle there.
- **Instrumented tests**: `./gradlew connectedDebugAndroidTest` runs `app/src/androidTest/` and needs a device or emulator. It has no `--tests` line in `.claude/test-commands`, and the `tests` agent runs it with a 600000 ms timeout. [kit: delete this bullet when the project has code and no instrumented tests; an empty repo keeps it]

### claude.quality

- **ktlint**: the `PostToolUse` hook in `.claude/settings.json` runs `ktlint -F --relative` on each `.kt` or `.kts` file written with Edit or Write inside this repo. It formats the file in place and, when a violation is left that ktlint cannot correct, exits 2 and hands it to Claude as hook feedback. It stays quiet when `ktlint` is not installed (`brew install ktlint`, which pulls in `openjdk`). The formatter restructures code, not only whitespace (a block body holding one `return` became an expression body), so re-read a file before a second Edit to it. A hook gets the edited path as JSON on stdin (`tool_input.file_path`); Claude Code sets no `$CLAUDE_FILE_PATHS`, and a hook that loops over it never runs. A changed hook applies to the running session. Bash edits (`sed`, heredocs) skip the hook, so edit Kotlin files with Edit or Write. `/open-pr` lints the changed files again without `-F`, which catches a file edited another way or a hook that stopped running
- **Never suppress**: a violation the hook hands back is fixed in the code, never with `@Suppress("ktlint:standard:<rule-id>")`. `.editorconfig` sets `ktlint_function_naming_ignore_when_annotated_with = Composable`, without which every PascalCase `@Composable` function fails `standard:function-naming`: when that rule fires on a Composable, check that line before touching the code
- **Android Lint**: `/open-pr` runs `./gradlew lintDebug`, which writes `app/build/reports/lint-results-debug.html`. `warningsAsErrors` and `abortOnError` in `android { lint { } }` decide what fails the task. [kit: state which of the two this project sets, from the app module's build file, or write "This project sets neither"; for an empty repo, "Neither is set yet"]
- **detekt** [kit: keep this bullet only when the project applies the detekt plugin `io.gitlab.arturbosch.detekt`, otherwise delete it]: `/open-pr` runs `./gradlew detekt` after Android Lint. Fix the code, never suppress

### open-pr.preflight

- **Android tools**: `command -v ktlint` must print a path, because the hook skips quietly without ktlint and step 2 cannot run, and Gradle must find the Android SDK (`ANDROID_HOME` set, or `local.properties` present). If either is missing, stop and report which.

### open-pr.lint

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- '*.kt' '*.kts' | xargs ktlint --relative
./gradlew lintDebug
```

[kit: add `./gradlew detekt` as a third line only when the project applies the detekt plugin `io.gitlab.arturbosch.detekt`; otherwise leave it out.]

ktlint exits 1 when it finds violations and prints them on stdout; the first command must print none. It checks formatting as well as style, so a flagged file was edited another way (Bash, Android Studio) or the hook stopped running: run `ktlint -F --relative` on the flagged files and commit them as `chore: apply ktlint`. If no `.kt` or `.kts` file changed, skip the first command. `./gradlew lintDebug` is Android Lint and cannot be limited to changed files: read its report in `app/build/reports/lint-results-debug.html` and fix the findings in files this PR touched.

### open-pr.build

```
{{BUILD_CMD}}
```

### open-pr.test

Run the unit tests and verify all pass:

```
{{TEST_CMD}}
```

If any fail, stop and report. Then run `./gradlew connectedDebugAndroidTest` when the project has instrumented tests and the diff touches code they cover; it needs a device or emulator. With none available, skip it and name in Verification which screens or behavior stay unverified.

### open-pr.localization

none

### open-pr.reviews

There are no auditor agents for Android yet, so 6c launches nothing in the background and runs the picked skills in this session.

| Review | Runs when the diff touches | Gated by 6a |
|---|---|---|
| `/code-review high` | any file | yes: skipped for a small diff |
| `/security-review` | `AndroidManifest.xml`, permissions, exported components, the network security config, a WebView, or token storage | no: runs at any size |

### open-pr.docs

| User-visible feature added or changed | [kit: the doc that lists features, such as the Features section of `README.md`] |
| A module added or removed, or the dependency injection, networking or persistence library changed | the matching module doc under `agent_docs/modules/` and the CLAUDE.md Conventions bullet |
| `.editorconfig`, ktlint, Android Lint or detekt configuration changed | the CLAUDE.md Code Quality Tools section |

### open-pr.verification

- **Lint**: ktlint on the changed files and `./gradlew lintDebug` (and `./gradlew detekt` when the project applies it), each with its result
- **Build**: `{{BUILD_CMD}}` and its result
- **Unit tests**: `{{TEST_CMD}}` with the pass count as the runner printed it
- **Instrumented tests**: `./gradlew connectedDebugAndroidTest` with the device or emulator it ran on, or "Instrumented: not run" naming the screens or behavior left unverified

### release.version

- **Where**: `versionCode` and `versionName` in `android { defaultConfig { } }` of the app module's build file. [kit: name the file (`app/build.gradle.kts` or `app/build.gradle`); if this project reads the two values from `gradle.properties` or the version catalog, name that file instead]
- **Choosing**: `versionName` is the user-visible version, `MAJOR.MINOR.PATCH`, chosen from the `[Unreleased]` entries in `CHANGELOG.md`: patch for fixes only, minor for features, major for breaking changes. The tag in step 7 is `v` plus this version.
- **Setting**: both values are raised for every release: `versionName` to the new version, `versionCode` to an integer higher than the last release's. Step 5 edits the file; there is no command to run.

### release.audit

Run `/code-review high` and `/security-review` over the whole release diff, `git diff main...{{DEFAULT_BRANCH}}`. There are no Android auditor agents yet.

[kit: keep this paragraph only when the Android skills plugin is installed, otherwise delete it] **Play policy**: before a build goes to a Play track, invoke `android-skills:play-policy-insights`, the plugin's audit of the code against Google Play policy (permissions and API hygiene, accounts and identity, data safety and privacy). Fix what it finds on `{{DEFAULT_BRANCH}}` before step 6, so the fixes land in the tagged build.

### release.distribution

Print this checklist for the user (manual Play Console steps, not automated):

1. Check out `main` (step 7 left `{{DEFAULT_BRANCH}}` checked out) and run `./gradlew bundleRelease`. The bundle's folder, `app/build/outputs/bundle/release/`, is not on the official page: confirm it after the first build. [kit: after the first `bundleRelease`, replace this sentence with the confirmed folder]
2. [kit: say how the release bundle is signed (a signing config in the app module's build file, or Play App Signing with an upload key), or delete this step]
3. Upload the bundle to the Internal testing track in Play Console, then promote it through Closed testing and Open testing to Production. [kit: keep the tracks this project uses]
4. [kit: name the crash and ANR reporting this project watches after a release, or delete this step]
