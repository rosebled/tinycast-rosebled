#!/bin/bash
# Release build + the TinycastTests suite (Swift Testing, `xcodebuild test`), stricter than
# sermelipharo's .space/gate.sh:
# - a run that leaves no verdict blocks: no result bundle, or a failed xcodebuild with no failed test;
# - a test that keeps failing is waived only when the same test exists on <base> and fails there
#   too. A test <base> lacks (this fork's own) never is.
# usage: gate.sh <base-sha>
set -uo pipefail
UP="${1:?base sha}"
cd "$(git rev-parse --show-toplevel)"
TMP="${RUNNER_TEMP:-$(mktemp -d)}"
retries=3

echo "::group::xcodebuild"
if ! xcodebuild -project Tinycast.xcodeproj -scheme Tinycast -configuration Release \
  -derivedDataPath "$TMP/gate-dd" ARCHS=arm64 ONLY_ACTIVE_ARCH=NO \
  CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- build > "$TMP/gate-build.log" 2>&1; then
  echo "::endgroup::"
  grep -E 'error:' "$TMP/gate-build.log" | head -40
  tail -40 "$TMP/gate-build.log"
  echo "::error::build failed"
  exit 1
fi
echo "::endgroup::"

# suite <dir> <name> [test-id…]: runs the suite (or only the given tests) in <dir> and prints one
# line per test that ran, "F <id>" when it failed and "P <id>" otherwise.
# Status: 0 a verdict, 3 none (no results, a full run with no tests, or xcodebuild failing without
# naming a failed test). A run of given tests may print nothing: a test that does not exist.
suite() {
  local dir=$1 name=$2 status id
  shift 2
  local only=()
  for id in "$@"; do only+=("-only-testing:TinycastTests/$id"); done
  rm -rf "$TMP/$name.xcresult"
  (cd "$dir" && xcodebuild test -project Tinycast.xcodeproj -scheme Tinycast \
    -destination "platform=macOS,arch=arm64" -derivedDataPath "$TMP/gate-test-dd-$(basename "$dir")" \
    -resultBundlePath "$TMP/$name.xcresult" CODE_SIGN_STYLE=Manual CODE_SIGN_IDENTITY=- \
    ${only[@]+"${only[@]}"}) > "$TMP/$name.log" 2>&1
  status=$?
  xcrun xcresulttool get test-results tests --path "$TMP/$name.xcresult" > "$TMP/$name.json" 2> /dev/null ||
    return 3
  python3 - "$TMP/$name.json" > "$TMP/$name.ids" <<'PY' || return 3
import json, sys
seen = {}
def walk(node):
    if node.get("nodeType") == "Test Case":
        ident = node.get("nodeIdentifier")
        if ident:
            seen[ident] = seen.get(ident, False) or node.get("result") == "Failed"
        return
    for child in node.get("children", []):
        walk(child)
for node in json.load(open(sys.argv[1])).get("testNodes", []):
    walk(node)
for ident, failed in seen.items():
    print(("F " if failed else "P ") + ident)
PY
  cat "$TMP/$name.ids"
  [ $# -gt 0 ] || [ -s "$TMP/$name.ids" ] || return 3
  [ $status = 0 ] || grep -q '^F ' "$TMP/$name.ids" || return 3
  return 0
}

# failed_ids <suite output>: the ids marked F, one per line.
failed_ids() { sed -n 's/^F //p' <<< "$1"; }

# lines <array> <text>: the text's non-empty lines into the array (macOS's bash 3.2 has no mapfile).
lines() {
  local line
  eval "$1=()"
  while IFS= read -r line; do [ -n "$line" ] && eval "$1+=(\"\$line\")"; done <<< "$2"
}

echo "::group::xcodebuild test"
out=$(suite . gate-tests)
status=$?
echo "::endgroup::"
if [ $status != 0 ]; then
  grep -E 'error:|\*\* TEST' "$TMP/gate-tests.log" | head -40
  tail -40 "$TMP/gate-tests.log"
  echo "::error::the test suite exited without a verdict; see the log above"
  exit 1
fi
failed=$(failed_ids "$out")
[ -z "$failed" ] && exit 0
echo "failed in the full run:"
sed 's/^/  /' <<< "$failed"

# Upstream has timing-bound tests that miss on a loaded runner.
still=$failed
for i in $(seq $retries); do
  lines ids "$still"
  out=$(suite . "gate-retry-$i" "${ids[@]}") || continue
  # Only an explicit pass clears a test; one the retry did not run stays failed.
  still=$(for t in "${ids[@]}"; do grep -qxF -- "P $t" <<< "$out" || echo "$t"; done)
  [ -z "$still" ] && break
done
while read -r t; do
  grep -qxF -- "$t" <<< "$still" || echo "::warning::$t is flaky: failed in the full run, passed on a retry"
done <<< "$failed"
[ -z "$still" ] && exit 0

wt="$TMP/gate-upstream"
git worktree add --force --detach "$wt" "$UP" > /dev/null
lines ids "$still"
regressions=()
for t in "${ids[@]}"; do
  verdict=pass
  for _ in $(seq $retries); do
    if ! out=$(suite "$wt" gate-base "$t"); then verdict=unknown; break; fi
    if grep -qxF -- "F $t" <<< "$out"; then verdict=fail; break; fi
    grep -qxF -- "P $t" <<< "$out" || { verdict=absent; break; }
  done
  case $verdict in
    fail) echo "::warning::$t fails on ${UP:0:7} too — not ours, ignored" ;;
    absent) echo "::error::$t exists only in this fork and fails" && regressions+=("$t") ;;
    unknown) echo "::error::$t gave no verdict on ${UP:0:7}, so its failure here can't be waived" && regressions+=("$t") ;;
    *) regressions+=("$t") ;;
  esac
done
git worktree remove --force "$wt"
[ ${#regressions[@]} -eq 0 ] && exit 0
echo "::error::the patches break: ${regressions[*]}"
exit 1
