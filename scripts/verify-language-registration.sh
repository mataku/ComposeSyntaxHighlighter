#!/usr/bin/env bash
# Verify that every language module is registered everywhere it has to be listed
# by hand. Static checks only: needs neither Gradle nor the grammar submodules.
#
# Usage:
#   bash scripts/verify-language-registration.sh

set -euo pipefail

cd "$(dirname "$0")/.."

failures=0

fail() {
  echo "FAIL: $1" >&2
  echo "      fix: $2" >&2
  failures=$((failures + 1))
}

require_line() {
  local file="$1" needle="$2" what="$3" fix="$4"
  grep -qF -- "${needle}" "${file}" || fail "${what} (${file})" "${fix}"
}

langs=()
while IFS= read -r lang; do
  langs+=("${lang}")
done < <(sed -n 's/^include(":languages:\([^"]*\)")$/\1/p' settings.gradle.kts)

if (( ${#langs[@]} == 0 )); then
  echo 'FAIL: no include(":languages:<name>") entries found in settings.gradle.kts' >&2
  exit 1
fi

for script in languages/*/build.gradle.kts; do
  lang="$(basename "$(dirname "${script}")")"
  require_line settings.gradle.kts "include(\":languages:${lang}\")" \
    "${lang}: module is not included" "add include(\":languages:${lang}\")"
done

ignored_packages="$(sed -n '/ignoredPackages += listOf(/,/)/p' build.gradle.kts)"

for lang in "${langs[@]}"; do
  dir="languages/${lang}"
  script="${dir}/build.gradle.kts"

  grammars="$(sed -n 's/^ *create("\([^"]*\)").*/\1/p' "${script}")"
  [[ -n "${grammars}" ]] || fail "${lang}: no create(\"<grammar>\") entry (${script})" \
    "declare each grammar as create(\"<name>\") { ... } on its own line"
  for grammar in ${grammars}; do
    grep -qF "\"${grammar}\"," <<<"${ignored_packages}" ||
      fail "${lang}: grammar '${grammar}' is not in apiValidation.ignoredPackages (build.gradle.kts)" \
        "add \"${grammar}\" (one entry per grammar, not per module); otherwise the generated TreeSitter* object becomes public ABI"
  done

  # generateNotice embeds the MIT text unconditionally.
  require_line "${script}" 'licenseSpdx.set("MIT")' "${lang}: grammar license is not MIT" \
    "stop and ask the maintainer; NOTICE generation only supports MIT"

  require_line build.gradle.kts "dokka(project(\":languages:${lang}\"))" \
    "${lang}: missing from the aggregated API docs" "add dokka(project(\":languages:${lang}\")) to dependencies"
  require_line samples/composeApp/build.gradle.kts "implementation(projects.languages.${lang})" \
    "${lang}: not wired into the demo" "add implementation(projects.languages.${lang}) and a DemoLanguage entry"
  require_line README.md "\`compose-syntax-highlight-${lang}\`" \
    "${lang}: artifact missing from the install table" "add a table row for compose-syntax-highlight-${lang}"
  grep -qxE " *- languages/${lang}" .github/workflows/publish.yml ||
    fail "${lang}: cannot be selected in the Publish workflow (.github/workflows/publish.yml)" \
      "add '- languages/${lang}' to inputs.module.options"

  version="$(sed -n 's/^VERSION_NAME=//p' "${dir}/gradle.properties")"
  if [[ "${version}" != *-SNAPSHOT ]]; then
    require_line docs/compatibility.md "| compose-syntax-highlight-${lang} | ${version} |" \
      "${lang}: no compatibility row for ${version}" "append a row for version ${version}"
  fi

  if [[ -z "$(find "${dir}/src/sharedTest" -name '*Test.kt' 2>/dev/null)" ]]; then
    fail "${lang}: no golden test under ${dir}/src/sharedTest" \
      "put it in sharedTest, not jvmTest, so it also runs on iOS"
  fi

  leaks="$(grep -rl 'TreeSitter' "${dir}/api" 2>/dev/null || true)"
  [[ -z "${leaks}" ]] || fail "${lang}: generated parser object leaked into ${leaks//$'\n'/, }" \
    "fix apiValidation.ignoredPackages, then re-run apiDump"
done

while IFS= read -r url; do
  repo="${url#https://github.com/}"
  repo="${repo%.git}"
  require_line README.md "- [${repo}](" "${repo}: grammar missing from the License section" \
    "add a bullet with the upstream copyright line"
done < <(git config --file .gitmodules --get-regexp '\.url$' | cut -d' ' -f2)

if (( failures > 0 )); then
  echo "${failures} problem(s) found" >&2
  exit 1
fi

echo "OK: ${#langs[@]} language modules are registered everywhere"
