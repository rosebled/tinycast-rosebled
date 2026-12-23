#!/bin/bash
# Rebuilds HEAD as <base> + .space/patches + .rosebled/patches. <base> is a commit of upstream Tinycast
# (abue-ammar/tinycast). The fork's own files are carried over from the current checkout. Every patch
# lands as its own commit: first .space's (taken over from sermelipharo/tinycast-space, applied by
# their .space/apply.sh) and one commit with apply.sh's rewrites, as sermelipharo's main had them;
# then ours, and one final commit holding .rosebled, .space and our rewrites.
# With ROSEBLED_CHECK=1 (the Linux job) nothing is derived, so it only proves every patch applies.
# With ROSEBLED_REFRESH=1 (the sync) each patch of both sets is re-cut from its commit against this base.
# usage: rebuild.sh <base-sha> <subject of the final commit>
set -euo pipefail
BASE="${1:?base sha}" SUBJECT="${2:?subject}"
cd "$(git rev-parse --show-toplevel)"

# Everything that exists only in this fork and is not a patch.
shopt -s nullglob
OWN=(.rosebled .space docs/plans .github/workflows/rosebled-*.yml)
# Kept out of every patch commit, and committed once at the end.
EXCLUDE=(':(exclude).rosebled' ':(exclude).space' ':(exclude)docs/plans' ':(exclude,glob).github/workflows/rosebled-*.yml'
  ':(exclude,glob)**/node_modules/**') # derive() installs these before 0121 restores their .gitignore line
keep="$(mktemp -d)"
present=()
for path in "${OWN[@]}"; do [ -e "$path" ] && present+=("$path"); done
tar -cf "$keep/own.tar" "${present[@]}"

# Upstream's #2144 deleted Raycast extension data at launch; #2160 removed that again. Never build a base
# in between: this fork keeps that data (docs/plans/raycast-extensions.md).
if git merge-base --is-ancestor 7a4d6d19 "$BASE" 2> /dev/null &&
   ! git merge-base --is-ancestor bbcb7b16 "$BASE" 2> /dev/null; then
  echo "base ${BASE:0:7} has upstream's Raycast-data cleanup (#2144) without its removal (#2160); build on a later upstream commit" >&2
  exit 1
fi
git checkout -q --detach "$BASE"
rm -rf .rosebled .space docs/plans
tar -xf "$keep/own.tar"
rm -rf "$keep"
echo "$BASE" > .rosebled/BASE
rm -f .space/UPSTREAM # sermelipharo's record of their base; .rosebled/BASE is ours
PROJECT_YML=""
[ -f project.yml ] && PROJECT_YML=1

# What a patch's sources need regenerated, as .space/apply.sh does for its own patches.
derive() {
  [ "${ROSEBLED_CHECK:-}" = 1 ] && return
  if ! git diff --quiet HEAD -- Scripts/raycast-runtime/src; then
    echo "rebuilding the extension runtime bundle"
    (cd Scripts/raycast-runtime && npx --yes pnpm@10 install --frozen-lockfile --silent && node build.mjs)
  fi
  # Any source added, deleted or renamed (anything but an in-place edit), or project.yml itself; only
  # while upstream still had XcodeGen (until #2141).
  [ -f project.yml ] || return 0
  if ! git diff --quiet HEAD -- project.yml ||
     [ -n "$(git status --porcelain --untracked-files=all -- Tinycast | grep -Ev '^( M|M |MM) ')" ]; then
    command -v xcodegen > /dev/null || brew install --quiet xcodegen
    echo "regenerating the Xcode project for changed sources"
    xcodegen generate --quiet
  fi
}

# Subject from the file name, body from the patch's row in .rosebled/README.md.
commit_patch() {
  local name="${1##*/}" body
  name="${name%.patch}"
  body="$(grep -F "| \`patches/$name.patch\` |" .rosebled/README.md | sed -E 's/^\| `[^`]+` \| (.*) \|$/\1/' || true)"
  git add -A -- . "${EXCLUDE[@]}"
  git commit -q -m "tinycast-rosebled ${name%%-*}: $(echo "${name#*-}" | tr '-' ' ')" ${body:+-m "$body"}
}

# sermelipharo's layer: their apply.sh commits each .space patch (it excludes only .space itself, so
# our own files wait outside the tree meanwhile) and leaves its rewrites for one commit.
park="$(mktemp -d)"
parked=()
for path in "${OWN[@]}"; do [ "$path" != .space ] && [ -e "$path" ] && parked+=("$path"); done
tar -cf "$park/own.tar" "${parked[@]}" && rm -rf "${parked[@]}"
# A failing .space patch must still leave .rosebled (report.sh) in place for the workflow.
trap 'tar -xf "$park/own.tar"; rm -rf "$park"' EXIT
SPACE_COMMIT=1 SPACE_REFRESH="${ROSEBLED_REFRESH:-}" SPACE_NO_DERIVE="${ROSEBLED_CHECK:-}" .space/apply.sh
trap - EXIT
tar -xf "$park/own.tar"
rm -rf "$park"
git add -A -- . "${EXCLUDE[@]}"
git commit -q -m "tinycast-space: README and rewrites" -m "sermelipharo's .space/apply.sh rewrites; each .space patch is its own commit below."

for patch in .rosebled/patches/*.patch; do
  echo "applying ${patch##*/}"
  git apply --3way --whitespace=nowarn "$patch"
  derive
  commit_patch "$patch"
  if [ "${ROSEBLED_REFRESH:-}" = 1 ]; then
    # The Xcode project is derived only while XcodeGen exists; after #2141 its edits belong in the patch.
    git diff --no-color --binary --full-index HEAD~1 HEAD -- . \
      ${PROJECT_YML:+':(exclude)Tinycast.xcodeproj'} ':(exclude)Tinycast/Resources/RaycastRuntime.generated.js' > "$patch"
  fi
done

# Rewrites rather than patches: these lines are .space's, and they edit them.
# The updater, About and Changelog links read this fork's releases, signed with this fork's leaf.
{ grep -rlF --include='*.swift' 'sermelipharo/tinycast-space' Tinycast || true; } | while read -r file; do
  echo "rewriting repository in $file"
  sed -i.bak 's#sermelipharo/tinycast-space#rosebled/tinycast-rosebled#g' "$file"
  rm -f "$file.bak"
done
if [ -f Tinycast/Windows/About/AboutView.swift ]; then
  sed -i.bak 's/"✨ Space Edition"/"🌹 Rosebled Edition"/; s/Space Edition"/Rosebled Edition"/g' \
    Tinycast/Windows/About/AboutView.swift
  rm -f Tinycast/Windows/About/AboutView.swift.bak
fi
# The README: this fork's intro and CHANGES.md on top of sermelipharo's, whose links point here.
if [ -f README.md ]; then
  grep -qxF '<!-- rosebled:changes -->' .rosebled/README.intro.md || {
    echo "README.intro.md lost its changes marker" >&2
    exit 1
  }
  perl -pi -e 's#sermelipharo/tinycast-space/(releases|issues)#rosebled/tinycast-rosebled/$1#g' README.md
  {
    awk -v changes=.rosebled/CHANGES.md \
      '$0 == "<!-- rosebled:changes -->" { while ((getline line < changes) > 0) print line; next } { print }' \
      .rosebled/README.intro.md
    cat README.md
  } > README.md.new
  mv README.md.new README.md
fi
# The launcher's prompt in Raycast's brighter grey; fails loudly once upstream reshapes those lines.
perl -0pi -e 's/(Text\(prompt\)\s*\n\s*\.font\([^\n]*\n\s*\.foregroundStyle\(Theme\.Colors\.)textTertiary\)/${1}textSecondary)/ or die "search prompt color not found\n"' \
  Tinycast/Palette/PaletteSearchField.swift

git add -A
git commit -q -m "$SUBJECT" -m "This fork's .rosebled and rewrites; each patch is its own commit below."

# sermelipharo's commits cite upstream issues; pushed again under new SHAs, they would post on them.
[ "${ROSEBLED_CHECK:-}" = 1 ] || .rosebled/scrub.sh
