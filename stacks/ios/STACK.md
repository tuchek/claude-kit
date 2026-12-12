# Stack: iOS

Swift and SwiftUI apps built with Xcode (an `.xcodeproj` or `.xcworkspace`, optionally with a SwiftPM package beside it), and plain SwiftPM packages. The hook runs SwiftFormat and SwiftLint, the `/open-pr` reviews are Axiom auditors, and releases go through TestFlight.

Source: Pulse-iOS, December 2026 (the template as it stood before the stack sheets, plus the live `/open-pr` auditor table, the `axiom:axiom-shipping` gate and the `xcode` MCP entry).

## Detect

| Signal | Meaning |
|---|---|
| `*.xcodeproj` or `*.xcworkspace` | iOS app: the full flavor below |
| `Package.swift` and no Xcode project | SwiftPM package: no scheme or simulator, so build is `swift build` and test is `swift test` |
| `Package.swift` beside an `.xcodeproj` | dual runner: `swift test` is the primary suite, the Xcode suite is the simulator fallback |
| `import SpriteKit` or an `SKScene` subclass in the sources | SpriteKit game: drop `rules/viewmodels.md` and `rules/services.md`, and add `axiom:spritekit-auditor` to the `open-pr.reviews` table |
| a `.xcstrings` String Catalog | localized app: keep the `translate` skill, `scripts/translate.py` and the localization step |
| a `supabase/` folder in this repo | also apply the backend sheet, app sheet first |
| a sibling Supabase backend repo | take what the backend sheet's `## Client repos` section gives (two pre-plan rows and the backend-check paths), and none of its files, hook or slots |

## Commands

Read the real values before writing any command. Never guess a scheme or a device.

- Scheme: `xcodebuild -list -json` from the repo root (project or workspace). With one scheme, use it; with several, take the one named like the app and ask when unclear. When `xcodebuild` cannot read the project, ask the user for the scheme and say in the report that the build and test lines are unverified.
- Device: `xcrun simctl list devices available`. Take the newest iPhone listed, unless the user names one that is listed. A device that is not listed makes every `xcodebuild` line fail.
- Project flag: `-project <Name>.xcodeproj`, or `-workspace <Name>.xcworkspace` when a workspace exists.

For an app with an Xcode project:

- `{{BUILD_CMD}}`: `xcodebuild -project <Name>.xcodeproj -scheme <scheme> -destination 'platform=iOS Simulator,name=<device>' build 2>&1 | tail -20`. In a dual-runner repo (a SwiftPM package beside the project, and an Xcode test target) write `build-for-testing` in place of `build`: it also compiles the Xcode test targets
- `{{TEST_CMD}}`: `swift test` when a SwiftPM package sits beside the project, otherwise `xcodebuild test -project <Name>.xcodeproj -scheme <scheme> -destination 'platform=iOS Simulator,name=<device>' 2>&1 | tail -20`, the same text as its line in `.claude/test-commands`

For a plain SwiftPM package: `{{BUILD_CMD}}` is `swift build` and `{{TEST_CMD}}` is `swift test`.

`{{LINT_CMD}}` is the same two lines in both cases:

```
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- '*.swift' | xargs swiftlint lint --quiet --force-exclude
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- '*.swift' | xargs swiftformat --lint
```

In a dual-runner repo `{{TEST_CMD}}` is `swift test`, and CLAUDE.md's "How to test" gets a second code block under the first, after the line "Simulator suite (slow, `/release` step 3 runs it):", holding the `xcodebuild test` line. `.claude/test-commands` holds both.

A repo with no code yet: use the project's intended name as the scheme, the newest iPhone simulator from `xcrun simctl list devices available`, and `swift build` plus `swift test` for a package. Say in the summary that the scheme is a guess until the project exists.

`{{SRC_DIR}}` and `{{TEST_DIR}}` are the app's source folder and its test folder (the folders holding the `.swift` files and the `*Tests` target).

## Tokens

None beyond SETUP's table.

## Files

| Source (in this folder) | Destination | When |
|---|---|---|
| `dot-claude/settings.json` | `.claude/settings.json` | always; one smoke test after copying (After setup) |
| `dot-claude/rules/app-entry.md` | `.claude/rules/app-entry.md` | apps with a SwiftUI `App` entry (an `@main` struct) and a dependency container |
| `dot-claude/rules/services.md` | `.claude/rules/services.md` | apps with a service or manager layer; not a SpriteKit game |
| `dot-claude/rules/swift-views.md` | `.claude/rules/swift-views.md` | every SwiftUI project |
| `dot-claude/rules/tests.md` | `.claude/rules/tests.md` | every project with Swift Testing tests |
| `dot-claude/rules/viewmodels.md` | `.claude/rules/viewmodels.md` | apps with ViewModels; not a SpriteKit game |
| `dot-claude/skills/translate/` | `.claude/skills/translate/` | apps localized with a String Catalog |
| `scripts/translate.py` | `scripts/translate.py` | with the `translate` skill |

The rule files are Pulse's, kept as working examples of the shape: short, pattern-shaped lessons, one file per layer. Their code samples and a few lines name Pulse types and views. After copying, do four things and no more: replace the names that begin with `Pulse` (`PulseApp`, `PulseCore`, `PulseTests`, `import Pulse`) with the project's; delete a section whose subject the project does not have (Localization without a String Catalog); check each rule's `paths:` patterns against the project's files with Glob and adjust a pattern that matches none (After setup says why); and keep every other lesson as it is, even where its example names a Pulse view (`HeroHeaderView`, `CityPickerView`), because the example still shows the pattern. A rule file the project has no layer for is not copied. New lessons are appended to these files as they emerge. After setup says what their frontmatter does.

## Test commands

Lines for `.claude/test-commands`, one per line, run exactly as written. Fill the bracketed values with the project, scheme and device from Commands. Keep the `swift test` pair only when a SwiftPM package exists, and the two `xcodebuild` lines only when an Xcode project exists.

```
swift test
swift test --filter <filter>
xcodebuild test -project [kit: Name].xcodeproj -scheme [kit: scheme] -destination 'platform=iOS Simulator,name=[kit: device]' 2>&1 | tail -20
xcodebuild test -project [kit: Name].xcodeproj -scheme [kit: scheme] -destination 'platform=iOS Simulator,name=[kit: device]' -only-testing:<filter> 2>&1 | tail -20
```

## MCP

Add this entry to `.mcp.json` under `mcpServers`. It needs Xcode on the machine (`xcrun mcpbridge` ships with it); `axiom:axiom-xcode-mcp` covers setup and troubleshooting.

```json
"xcode": {
  "command": "xcrun",
  "args": ["mcpbridge"]
}
```

Delete the entry when the project is built with the command line only.

## After setup

- **Tools**: `brew install swiftformat swiftlint jq`. The hook skips a tool that is not installed and exits 0, so a missing tool means silent no-ops: confirm with `command -v swiftformat swiftlint`. `jq` must be on PATH, because the hook reads the edited path from its JSON stdin.
- **Config files**: the hook reads the project's `.swiftformat` (formatting rules) and `.swiftlint.yml` (lint rules). Where one is missing, do not write rules of your own: the tool then runs on its defaults, a stricter lint than most projects keep, so say in your final report that the file is the user's to add. When `.swiftlint.yml` has an `excluded:` list, add `allow_zero_lintable_files: true` to it, otherwise an edit to an excluded file fails the hook with "No lintable files found". Do not enable analyzer-only rules (`unused_declaration`, `unused_import`) under `opt_in_rules:`: they belong under `analyzer_rules:`.
- **What the hook does**: it receives the edited file's path as JSON on stdin (`tool_input.file_path`; Claude Code sets no `$CLAUDE_FILE_PATHS`, and a hook that loops over it never runs). It skips a file outside the repo, compares paths without letter case, counts trees under `.claude/worktrees/` as inside, and acts on `.swift` files only. SwiftFormat rewrites the file in place, then `swiftlint lint --quiet --strict --force-exclude` lints it and the hook exits 2 on a violation, which hands the violations to Claude. A changed hook applies to the running session.
- **Smoke test**: pipe `{"tool_input":{"file_path":"<repo>/<some>.swift"}}` into the hook command with `CLAUDE_PROJECT_DIR=<repo>` set. A clean file exits 0. A file holding `let s = x as! String` exits 2 with a `force_cast` violation (checked with swiftlint on this Mac, December 2026).
- **Axiom plugin**: the pre-plan table and the review auditors come from it. `claude plugin marketplace add CharlesWiltgen/Axiom`, then in Claude Code `/plugin install axiom@axiom-marketplace`. Without it, replace the `claude.pre-plan` body with SETUP's one line ("None apply; verify APIs with the `docs` agent.") and the `open-pr.reviews` table with a single `/code-review high` run that 6a gates.
- **Localization**: when the project is localized, rewrite the `translate` skill's language list, tone rules and product context (its `[kit:]` markers), and the language list inside `scripts/translate.py`.
- **Rule frontmatter**: each rule file scopes itself with a `paths:` list, the one frontmatter key Claude Code reads in a rule, so a rule loads only once Claude reads a file that matches one of its patterns. A pattern that matches no file in the project silences its rule, so check each one against the project's files with Glob and adjust it: `**/Tests/**/*.swift` matches nothing under a `MyAppTests/` folder (which is why `tests.md` lists `**/*Tests/**/*.swift` too), and `**/*App.swift` finds the app entry only when its file name ends in `App.swift`. A rule whose patterns no file of the project can match is not copied.

## Slots

A slot's body replaces its marker line verbatim. When the project has no String Catalog, write `none` for `open-pr.localization`: the core then drops the Localization section of `.claude/open-pr.md`, and the numbering stays. The `--sim` argument note belongs in the opening paragraph of `.claude/open-pr.md` (its marker names it), because step 6c below uses it.

### claude.pre-plan

Invoke the single most relevant skill before writing a plan or code; a second only if the first cross-links to it. The global `/implement` reads this table.

| Area | Skill |
|------|-------|
| SwiftUI views, layout, navigation, animations | `axiom:axiom-swiftui` |
| ViewModels / async / actors | `axiom:axiom-concurrency` |
| Data / persistence / Codable | `axiom:axiom-data` |
| Networking / API calls | `axiom:axiom-networking` |
| Testing | `axiom:axiom-testing` |
| Location / MapKit | `axiom:axiom-location` |
| System integration (widgets, push, background tasks, IAP) | `axiom:axiom-integration` |
| Performance / memory | `axiom:axiom-performance` |
| Accessibility (VoiceOver, Dynamic Type, contrast) | `axiom:axiom-accessibility` |
| Camera, photos, media | `axiom:axiom-media` |
| Build settings, Swift language mode, test targets | `axiom:axiom-build` |
| App Store, TestFlight | `axiom:axiom-shipping` |

The `axiom:` skills come from the Axiom plugin (`/plugin install axiom@axiom-marketplace` after `claude plugin marketplace add CharlesWiltgen/Axiom`). Plugin skills are not copied into the project. [kit: with a companion Supabase backend, add the two rows from the backend sheet's `## Client repos` section to the table, and here the sentence that section gives for after the table; otherwise delete this marker]

### claude.conventions

- **Build settings**: [kit: read `SWIFT_VERSION`, `SWIFT_APPROACHABLE_CONCURRENCY` and the default actor isolation from the project's build settings and state them in one line; say whether the project uses `PBXFileSystemSynchronizedRootGroup`, which means new files need no pbxproj edit]
- **Localization**: [kit: only for an app with a String Catalog: the supported languages, the in-app language switch if there is one, and that user-facing text goes through the catalog. Delete this bullet otherwise]
- **Identifiers**: [kit: only for a localized app: identifiers and string keys are English, and localized words appear only in translated string values. Delete this bullet otherwise]

### claude.quality

- **SwiftFormat**: the `PostToolUse` hook in `.claude/settings.json` formats each `.swift` file in this repo written with Edit or Write (rules in `.swiftformat`, the tool's defaults while the project has no such file), and `/open-pr` checks the changed files with `swiftformat --lint`, which catches a hook that stopped running. The hook skips a file outside the repo and compares paths without letter case, because the same folder can arrive as `Org/My-App` or `org/my-app`; trees under `.claude/worktrees/` count as inside. A hook gets the path as JSON on stdin (`tool_input.file_path`); Claude Code sets no `$CLAUDE_FILE_PATHS`, and a hook that loops over it never runs. Bash edits (`sed`, heredocs) skip the hook, so edit Swift files with Edit or Write. A changed hook applies to the running session
- **Formatting restructures code**: SwiftFormat rewrites more than whitespace between Edits. It turned `let s = any as! String` followed by `return s` into `return any as! String`, and its `unusedArguments` rule rewrites a declaration that one Edit leaves unused before the next Edit lands (a new init parameter `createdAt: Date? = nil` became `createdAt _:`, and the assignment added next became `createdAt = createdAt`). Add a parameter in the same Edit as its first use, and edit one file one Edit at a time
- **SwiftLint**: the same hook then lints the file with `--quiet --strict --force-exclude` and exits 2 on a violation (a `force_cast` is one), which hands the violations to Claude. `allow_zero_lintable_files: true` in `.swiftlint.yml` keeps an excluded file from failing the hook with "No lintable files found". `/open-pr` lints changed files with `--force-exclude` so the exclusions hold. Never suppress rules with `// swiftlint:disable`, fix the underlying code instead

### open-pr.preflight

none

### open-pr.lint

```bash
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- '*.swift' | xargs swiftlint lint --quiet --force-exclude
git diff {{DEFAULT_BRANCH}}...HEAD --name-only --diff-filter=d -- '*.swift' | xargs swiftformat --lint
```

`--force-exclude` honours the `excluded:` list in `.swiftlint.yml` for explicitly passed paths. Verify zero warnings and zero errors in the changed files and fix any before proceeding. SwiftFormat must report `0/N files require formatting`: the PostToolUse hook formats every Swift file written with Edit or Write, so a flagged file was edited another way (Bash, Xcode) or the hook stopped running. Run `swiftformat` on the flagged files and commit them as `chore: apply SwiftFormat`. If no Swift files changed, skip.

### open-pr.build

```
{{BUILD_CMD}}
```

[kit: keep this paragraph only in a dual-runner repo, where the build line above is the `build-for-testing` one; otherwise delete it] `build-for-testing` also compiles the Xcode test targets, the only place a nonisolated suite calling MainActor app code fails, because `swift test` compiles the same tests without the app's default isolation.

A failure here is a compile error in the app or its test targets, or a scheme or simulator that no longer exists: re-read `xcodebuild -list -json` and `xcrun simctl list devices available` before changing code.

### open-pr.test

Run `{{TEST_CMD}}` and verify all tests pass. If any fail, stop and report.

The slow simulator suite, when `{{TEST_CMD}}` is the quick SwiftPM one, runs in `/release` step 3, not here.

### open-pr.localization

Run `python3 scripts/translate.py stats`. If any strings are missing translations:

1. Invoke `/translate` to generate them
2. Commit as `chore: add missing translations`
3. Include the 5 sample translations from `/translate` in the PR body under "Translations to review"

If coverage is already 100%, continue.

### open-pr.reviews

Pick at most 3 auditors. They come from the Axiom plugin; without it, run `/code-review high` once instead. Walk the table top to bottom against the changed file types and take the first 3 matches:

| Auditor | Runs when the diff touches |
|---|---|
| `axiom:concurrency-auditor` | `*ViewModel.swift`, actors, async logic |
| `axiom:security-privacy-scanner` | `*Service.swift`, networking, `*Manager.swift`, data persistence |
| `axiom:swiftui-performance-analyzer` | `*View.swift` |
| `axiom:accessibility-auditor` | `*View.swift` |
| `axiom:memory-auditor` | `*ViewModel.swift`, observers, async logic |
| `axiom:swift-performance-analyzer` | `*Manager.swift`, data persistence |

[kit: adapt the file patterns to the project's naming. For a SpriteKit game, add the row `| axiom:spritekit-auditor | scene, node, physics and action code |` at the top and drop the rows for files the game does not have]

**What the 6a diff-size gate does here**: it skips every auditor above (this step and their launch in 6c), and the PR body carries 6a's "Review skipped (small diff: X files, Y lines)." note. It does not skip the simulator run below, which still runs when `--sim` is given. No review skill is picked on iOS, so the "run the picked review skills" line in 6c has nothing to run.

**Extra for 6c, `--sim`**: if the arguments contain `--sim`, also launch `axiom:simulator-tester` in the background against the changed screens, and tell the user up front that it can take up to an hour. Without `--sim`, the PR body's Verification section says "Simulator: not run" and names the UI that is therefore unverified.

### open-pr.docs

| User-visible feature added | [kit: the product overview and the README feature list, when the project has them; delete the row otherwise] |
| App entry or dependency container changed, or a manager or service added | [kit: the module doc that lists key files and structure, when the project has one; delete the row otherwise] |
| [kit: keep this row only for a localized app] A language added or removed | the language lists in `.claude/skills/translate/SKILL.md` and `scripts/translate.py` |
| New data collected, or an SDK added | `PrivacyInfo.xcprivacy` and the App Store privacy answers |

### open-pr.verification

- Build: the result of `{{BUILD_CMD}}`
- Tests: `{{TEST_CMD}}`, with the pass count
- Lint: SwiftLint violations and the `swiftformat --lint` result for the changed files
- [kit: keep this bullet only for a localized app] Localization: the coverage `scripts/translate.py stats` reports, and whether step 5 added translations
- Simulator: the `axiom:simulator-tester` result when `--sim` ran, otherwise "Simulator: not run" and the UI that is therefore unverified
- Unverified: what only a device shows (VoiceOver speech, Sign in with Apple, real pushes, Airplane mode)

### release.version

Read `MARKETING_VERSION` from [kit: the `project.pbxproj` inside the project's `.xcodeproj`, or the xcconfig that sets it]. Versioning is semantic (`MAJOR.MINOR.PATCH`).

Only `MARKETING_VERSION` changes at release. [kit: say how the build number is raised: `CURRENT_PROJECT_VERSION` per build by an auto-increment script, by Xcode Cloud, or by hand before each archive]

When the user wants a different version than the one in the file, step 5 sets `MARKETING_VERSION` to it in every build configuration of the app target, with Edit.

### release.audit

Launch the `axiom:health-check` agent (orchestrates all auditors project-wide).

**Shipping gate**: invoke the `axiom:axiom-shipping` skill. The build goes to external testers, so check what Beta App Review needs, export compliance (`ITSAppUsesNonExemptEncryption` in `Info.plist`) and the privacy manifest (`PrivacyInfo.xcprivacy`). Fix gaps on `{{DEFAULT_BRANCH}}` before step 6, so they land in the tagged build. Items that can only be done in App Store Connect join the step 8 checklist.

### release.distribution

Print this checklist for the user (manual Xcode steps, not automated):

1. Open Xcode on `main` and select [kit: the release build configuration, `Release` unless the project defines its own]
2. Product, Archive
3. Distribute to App Store Connect
4. Add internal testers, then the external beta group
5. Monitor crash reports via Xcode Organizer

Add the App Store Connect items from step 4 to that list. For an App Store release beyond TestFlight, also: screenshots at the sizes App Store Connect asks for, description, keywords and categories, privacy nutrition labels that match `PrivacyInfo.xcprivacy`, and review notes when the reviewer needs them.
