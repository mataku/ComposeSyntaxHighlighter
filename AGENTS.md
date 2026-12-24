# ComposeSyntaxHighlighter

Kotlin Multiplatform library (Android, JVM, iosArm64, iosSimulatorArm64) that turns `tree-sitter` query captures into an `AnnotatedString` and renders it with Compose Material3 `Text`. Web targets are out of scope.

Production code lives in `commonMain`. Module responsibilities and public API: [`docs/modules.md`](docs/modules.md).

## Judgement rules

- Pick the simplest design that satisfies the requirement; do not add abstractions for hypothetical reuse.
- Make routine calls yourself. Stop and ask, with 1–2 options and their trade-offs, when the plan cannot be followed as written: a missing dependency, an API that behaves differently than assumed, or an out-of-scope file that needs changing.
- Report anything that drifted from the original instructions.

## Commands

```bash
./gradlew jvmTest -x :benchmarks:jvm:jvmTest   # benchmarks are slow; run them only when needed
./gradlew spotlessApply                        # CI fails on unformatted code
./gradlew apiCheck                             # after a public API change: apiDump, then review the diff
bash scripts/verify-language-registration.sh   # after adding, removing or re-versioning a language module
```

`.klib.api` dumps can only be generated on macOS. On other hosts, say so instead of hand-editing them.

## Read before you change

| Change | Read first |
|---|---|
| Convention plugin, CMake/NDK, parser ABI, grammar submodule pins | [`docs/build-logic.md`](docs/build-logic.md) |
| Versions, releases, NOTICE | [`RELEASING.md`](RELEASING.md), [`docs/publishing.md`](docs/publishing.md) |
| New language module | `.claude/skills/add-tree-sitter-language/SKILL.md` |
| New built-in theme | `.claude/skills/add-syntax-theme/SKILL.md` |

## `:languages:swift` has a local `parser.c`

`tree-sitter-swift` gitignores `src/parser.c`, so the build generates it, but only when the file is missing. A local copy goes stale when `treesitterAbi` or the submodule pin changes. To refresh it:

```bash
rm languages/swift/tree-sitter-swift/src/parser.c && ./gradlew :languages:swift:generateParserSource
```

## Documentation paths

Write design specs to `docs/specs/YYYY-MM-DD-<topic>-design.md` and implementation plans to `docs/plans/YYYY-MM-DD-<topic>-plan.md`, not to a tool or skill default such as `docs/superpowers/`.
