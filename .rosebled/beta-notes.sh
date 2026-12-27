#!/bin/bash
# Prints a beta release's notes, laid out like upstream's beta notes: upstream's "What's Changed" for
# the same tag, then an install block with the channel, version, bundle id and commit, as upstream's does.
# usage: beta-notes.sh <tag> <commit>   (needs GH_TOKEN; CANDIDATE=true for a fork-only candidate)
set -euo pipefail
TAG="${1:?tag}" SHA="${2:?commit}" VERSION="${1#v}"
UPSTREAM_REPO=abue-ammar/tinycast
REPO="${GITHUB_REPOSITORY:-rosebled/tinycast-rosebled}"
cd "$(git rev-parse --show-toplevel)"

if [ "${CANDIDATE:-}" = true ]; then
  BASE="$(git show "$SHA:.rosebled/BASE" | tr -d '\n')"
  HEADER="Candidate beta of [Tinycast Rosebled Edition](https://github.com/$REPO#what-rosebled-adds): this fork's
\`main\` on upstream [\`${BASE:0:7}\`](https://github.com/$UPSTREAM_REPO/commit/$BASE), with no upstream beta
behind it. The Beta channel keeps it until a higher version comes out."
  BODY=""
else
  HEADER="Beta of [Tinycast Rosebled Edition](https://github.com/$REPO#what-rosebled-adds): this fork's \`main\`,
which already carries upstream [Tinycast Beta $VERSION](https://github.com/$UPSTREAM_REPO/releases/tag/$TAG),
with [\`.space/patches\`](https://github.com/$REPO/tree/main/.space/patches) (from [sermelipharo/tinycast-space](https://github.com/sermelipharo/tinycast-space))
and this fork's [\`.rosebled/patches\`](https://github.com/$REPO/tree/main/.rosebled/patches) on top."
  # Bare #123 would resolve against this repository, so it points at upstream, as notes.sh does.
  BODY="$(gh release view "$TAG" -R "$UPSTREAM_REPO" --json body -q .body |
    perl -pe 's{(^|[\s(])#(\d+)\b}{$1\[#$2\](https://github.com/abue-ammar/tinycast/pull/$2)}g')"
  # This fork's builds are self-signed, so upstream's Developer ID / notarization entries would mislead.
  BODY="$(sed '/<!-- tinycast:install -->/,$d' <<< "$BODY" | { grep -viE '^\s*[-*].*(developer id|notari[sz])' || true; })"
fi

{
  echo "$HEADER"
  echo
  if [ -n "$BODY" ]; then
    echo "$BODY"
    echo
  fi
  echo "<!-- tinycast:install -->"
  echo
  echo "**Channel:** beta · **Version:** $VERSION · **Bundle ID:** \`com.tinycast.app\`"
  echo "Built from $SHA."
  echo
  echo "Already on Rosebled Edition? Settings → About → *Update Channel* → *Beta*, and it updates itself to"
  echo "each beta and to any newer release. Otherwise download \`Tinycast-$VERSION.dmg\`, drag Tinycast to"
  echo "Applications, then run \`xattr -dr com.apple.quarantine /Applications/Tinycast.app\` once — the build"
  echo "is self-signed. Betas share your data and settings with the stable app."
  echo
  echo "<!-- rosebled:notes-from $UPSTREAM_REPO -->"
}
