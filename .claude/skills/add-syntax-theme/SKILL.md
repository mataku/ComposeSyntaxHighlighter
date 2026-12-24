---
name: add-syntax-theme
description: Workflow for adding a new built-in `SyntaxTheme` to `:core` by mirroring the most recently added theme family (license check, every touchpoint, verification). Run only when invoked explicitly via slash command.
disable-model-invocation: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Glob
  - Grep
  - Bash(./gradlew:*)
  - Bash(bash scripts/verify-notice.sh:*)
  - Bash(git grep:*)
  - Bash(git log:*)
  - Bash(grep:*)
  - Bash(ls:*)
  - Skill(git-commit)
---

# Adding a new built-in syntax theme

The existing themes are the specification. Derive code shapes and field lists from the latest theme family.

## 1. Verify the license

All built-in themes today are MIT. If the upstream palette is not MIT or a permissive equivalent (Apache-2.0, BSD), stop and ask the user before writing anything. Copy only colors, never upstream source files.

## 2. Find every touchpoint from the latest theme family

Identify the most recently added family (`git log --oneline -- core/src/commonMain/kotlin/io/github/mataku/compose/highlight/core/SyntaxTheme.kt`), then list everywhere it appears:

```bash
git grep -n -i '<LatestFamily>' -- ':!docs/plans' ':!docs/specs' ':!.claude' ':!CHANGELOG.md'
```

Every hit is a place the new theme must also appear, in the same shape and order. Two hits carry the checks for the rest, so do not miss them:

- `bundledThemes` in `SyntaxThemeTest` makes the tests require every typed field and a background.
- The keyword list in `scripts/verify-notice.sh` makes CI require the NOTICE attribution. The keyword must be a substring of the new NOTICE entry.

## 3. Rules that are not visible in code

- **Naming:** `<Family><Variant>` PascalCase using the upstream's canonical capitalization (`GitHubLight`, not `GithubLight`). Single-variant themes drop the suffix.
- **Multi-variant families** get one README license bullet and one NOTICE block, not one per variant.

## 4. Verify

```bash
./gradlew :core:jvmTest
./gradlew apiDump
./gradlew :samples:androidApp:assembleDebug
./gradlew publishToMavenLocal -PRELEASE_SIGNING_ENABLED=false --no-configuration-cache
bash scripts/verify-notice.sh
```

`apiDump` updates the `.klib.api` files only on macOS. Add a `CHANGELOG.md` entry under `## [Unreleased]`.

When the user asks for a commit, use the `git-commit` skill.
