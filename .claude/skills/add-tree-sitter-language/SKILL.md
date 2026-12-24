---
name: add-tree-sitter-language
description: End-to-end workflow for adding a new tree-sitter-backed language module (grammar selection with ABI accept-window check, submodule add, Gradle wiring, Language object, golden tests, demo wiring, registration check). Run only when invoked explicitly via slash command.
disable-model-invocation: true
allowed-tools:
  - Read
  - Write
  - Edit
  - Glob
  - Grep
  - Bash(git submodule:*)
  - Bash(git -C *)
  - Bash(./gradlew:*)
  - Bash(bash scripts/verify-language-registration.sh:*)
  - Bash(bash scripts/verify-notice.sh:*)
  - Bash(bash scripts/verify-jvm-natives.sh:*)
  - Bash(grep:*)
  - Bash(ls:*)
  - Bash(unzip -p:*)
  - Skill(git-commit)
---

# Adding a new tree-sitter language module

The existing modules are the specification. Mirror the closest one:

| Case | Mirror |
|---|---|
| Single grammar | `languages/ruby`, `languages/rust` |
| Grammar in a subdirectory of the submodule | `languages/xml` |
| Several grammars in one module | `languages/markdown`, `languages/typescript` |
| Queries reused from a sibling module | `languages/typescript` |
| Hand-curated `highlights.scm` | `languages/javascript` |

This file covers only what those modules do not show.

## 1. Pick the grammar and the pin

Search `github.com/tree-sitter` first, then `github.com/tree-sitter-grammars`. Use another repository only when neither has a usable grammar, and say why.

**License:** if the grammar is not MIT, stop and ask the user before going further. The NOTICE generator always emits the MIT text.

**ABI:** `git submodule add` checks out upstream HEAD. Read the ABI of its parser:

```bash
git submodule add https://github.com/<owner>/tree-sitter-<lang>.git languages/<lang>/tree-sitter-<lang>
grep '#define LANGUAGE_VERSION' languages/<lang>/tree-sitter-<lang>/src/parser.c
```

It must be inside the accept window of the pinned `ktreesitter`, noted in the comment on `treesitterAbi` in `gradle/libs.versions.toml`. ABI 14 and 15 are both in use by existing modules. The build does not detect a mismatch; it surfaces as `Incompatible language version <N>` in the module's tests.

- Outside the window: check out the newest tag whose `parser.c` is inside it, and `git add` the submodule again. Any ABI inside the window is fine, so do not move a working pin to get a higher one.
- No usable tag: stop and tell the user. Widening the window means bumping `ktreesitter`, which is a separate, repo-wide change.
- No `parser.c` at all (as in `tree-sitter-swift`): fine, the build generates it. The submodule then shows as dirty in `git status`; do not stage that.

## 2. Create the module

Mirror `build.gradle.kts`, `gradle.properties`, `CHANGELOG.md`, the `Languages.<Lang>` property and the golden test of the module you chose, then add the `include` to `settings.gradle.kts`.

- The grammar key in `create("<name>")` sets the package, `io.github.mataku.compose.highlight.<name>`. In a single-grammar module it must equal `languageName`.
- List `src/scanner.c` in `sources` only if the grammar has one.
- Copy `licenseCopyright` verbatim from the submodule's LICENSE. When a module draws from several repositories, separate the entries with semicolons and add the repository in parentheses.
- Set `cSymbol` when the exported C symbol is not `tree_sitter_<name>`.
- The generated `CMakeLists.txt` files are gitignored; do not commit them.
- In a multi-grammar module the alphabetically first grammar is "primary" in the generated CMake files and headers, whichever one is canonical. This is harmless.

## 3. When a golden test fails

Read the spans in the failure message first.

- **Unexpected capture name:** upstream may tag a construct differently (Rust integers are `@constant.builtin`). Check with `grep -n '@' <highlights.scm>`, then map that capture in the test theme. Do not weaken the assertion.
- **Capture that is a plain synonym of a typed field** (such as `float` for `number`): add it to `CAPTURE_ALIASES` in `SyntaxTheme.kt`. Mapping it only in the test theme leaves it unstyled for every consumer.
- **`Incompatible language version`:** pick a different pin (step 1). Do not patch `build-logic`.
- **`QueryError$Predicate: ... must be a string literal`:** ktreesitter miscounts arguments when one pattern has several predicates. Ship a curated `languages/<lang>/queries/highlights.scm` with a header that explains the deviation, as `languages/javascript` does.

## 4. Register the module

```bash
bash scripts/verify-language-registration.sh
```

It lists each place that still lacks the module and how to fix it. It does not cover the sample itself: add a 15–20 line snippet to `SampleCode.kt` and a `DemoLanguage` entry with its `when` branch in `HighlighterDemo.kt`.

## 5. Verify

```bash
./gradlew :languages:<lang>:apiDump
./gradlew jvmTest -x :benchmarks:jvm:jvmTest
./gradlew apiCheck
./gradlew :samples:androidApp:assembleDebug
./gradlew publishToMavenLocal -PRELEASE_SIGNING_ENABLED=false --no-configuration-cache
bash scripts/verify-notice.sh
bash scripts/verify-language-registration.sh
```

`apiDump` must produce both `api/jvm/<lang>.api` and `api/<lang>.klib.api`. The klib dump needs macOS; if you are elsewhere, tell the user it is missing. The registration check runs again here because it inspects the new dumps.

The bundled JVM libraries are checked by `scripts/verify-jvm-natives.sh`, which needs macOS and prebuilt Linux libraries. The publish workflow runs it.

When the user asks for a commit, use the `git-commit` skill.
