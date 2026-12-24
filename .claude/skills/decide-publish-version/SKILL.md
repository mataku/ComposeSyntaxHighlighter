---
name: decide-publish-version
description: Decide which version(s) to bump and which catalog values to update before publishing. Encodes the two-axis versioning rules for the core stack and language modules. Run only when invoked explicitly via slash command.
disable-model-invocation: true
allowed-tools:
  - Read
  - Grep
  - Glob
  - Bash(git diff:*)
  - Bash(git log:*)
  - Bash(git show:*)
  - Bash(grep:*)
  - Bash(ls:*)
  - Bash(./gradlew apiCheck:*)
  - Bash(bash scripts/verify-language-registration.sh:*)
---

# Decide publish version

Work out which modules need a new version, by how much, and how to publish them. Output the plan and stop: the maintainer edits, merges and triggers the workflow.

The event table is the authoritative encoding of the rules. If a change does not fit a row cleanly, ask the maintainer instead of guessing, because a wrong major bump forces every language to re-publish.

## 1. Identify the change

Derive the change from the diff since the last release tag (`core-stack-v*`, `<lang>-v*`, or `v*` for a coordinated release). Ask only about what the diff cannot tell you.

- **Grammar pin update:** compare `LANGUAGE_VERSION` in `src/parser.c` at the old and new pin.
- **`ktreesitter` bump:** compare `MIN_COMPATIBLE_LANGUAGE_VERSION` and `LANGUAGE_VERSION` in the tree-sitter headers of both releases. A higher minimum means the window narrowed.
- **`:core-api` change:** a removed or changed signature in the `core-api/api` dumps is binary-incompatible; an addition is not.

For each change, use the first row that applies. When a release holds several changes, take the highest bump per module.

## 2. Look up the event

| # | Event | Language X | Core stack | Catalog |
|---|---|---|---|---|
| 1 | Query or minor grammar fix in language X; ABI unchanged | **patch X** | unchanged | none |
| 2 | New capture added in language X; SPI unchanged, ABI unchanged | **minor X** | unchanged | none |
| 3 | Grammar submodule pin update in language X changes parser ABI; new ABI is inside the current ktreesitter accept window | **minor X** | unchanged | none |
| 4 | Catalog `treesitterAbi` value changes (only affects grammars whose `parser.c` is gitignored upstream — today: `swift`) | **minor** for affected languages | unchanged | bump `treesitterAbi` |
| 5 | ktreesitter bumped; accept window widens (new ABI accepted, no old ABI dropped) | unchanged. Optional **minor X** per language if you want to ride the wider ABI | minor or patch reflecting the catalog change | bump `ktreesitter` |
| 6 | ktreesitter bumped; accept window narrows (an old ABI is dropped) | **minor** for **every** language module — out-of-window ones with submodule pin updates, in-window ones to refresh the strict range | **major** for the core stack (`:core-api` cutoff) | bump `ktreesitter` and `coreApiCompatibleRange` (next major, e.g. `"[0.6, 1.0)"` → `"[1.0, 2.0)"`) |
| 7 | `:core-api` Kotlin SPI change, backward-compatible | unchanged | minor | `coreApiCompatibleRange` unchanged |
| 8 | `:core-api` Kotlin SPI change, binary-incompatible | **major** for every language, requiring rebuild | **major** | bump `coreApiCompatibleRange` (next major) |
| 9 | `:core` engine refactor; `:core-api` SPI unchanged | unchanged | patch or minor | none |
| 10 | `:material3*` UI improvement | unchanged | patch or minor on the affected UI module's release line | none |

The core stack (`:core-api`, `:core`, `:material3`, `:material3-text-field`) shares the root `VERSION_NAME` and moves as a unit. `SyntaxTheme` field and capture-mapping changes have extra coordination rules in `RELEASING.md`.

## 3. Turn the row into steps

Follow the matching section of `docs/publishing.md`:

| Rows | Section |
|---|---|
| 1, 2, 3 | A single language |
| 4 | A single language, once per affected language (grammar without a committed `parser.c`) |
| 5, 7, 9, 10 | Core stack |
| 6 | Runbook: ktreesitter accept window narrows |
| 8 | Same runbook, but every language gets a major bump and no pin changes |

When every module moves in one release, use **Publish all** instead of one run per module.

## 4. Pre-publish checks

Include these in the plan, since a Maven Central release cannot be withdrawn:

- `./gradlew jvmTest -x :benchmarks:jvm:jvmTest` and `./gradlew apiCheck` pass.
- `bash scripts/verify-language-registration.sh` passes (it requires a `docs/compatibility.md` row for each language version).
- After `./gradlew publishToMavenLocal -PRELEASE_SIGNING_ENABLED=false --no-configuration-cache`:
  - `bash scripts/verify-notice.sh <project-paths>` passes.
  - Each affected POM has the expected `tree-sitter-abi` property.
  - Each affected `.module` has the expected `coreApiCompatibleRange` as `strictly` on `compose-syntax-highlight-api`.

## 5. Report

- The matched row, with a short label.
- Files to edit, with old and new versions (`gradle.properties`, changelogs, `docs/compatibility.md`, the catalog).
- Other languages affected and their bump.
- The workflow to run: **Publish** with its `module=` value, or **Publish all**, and the resulting tag.
- Results of the checks you ran, and the ones left to run.
