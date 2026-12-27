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
  echo "Candidate beta of [Tinycast Rosebled Edition](https://github.com/$REPO#what-rosebled-adds): this fork's"
  echo "\`main\` on upstream [\`${BASE:0:7}\`](https://github.com/$UPSTREAM_REPO/commit/$BASE), with no upstream beta"
  echo "behind it. The Beta channel keeps it until a higher version comes out."
  echo
  echo "<!-- tinycast:install -->"
  echo
  echo "**Channel:** beta · **Version:** $VERSION · **Bundle ID:** \`com.tinycast.app\`"
  echo "Built from $SHA."
  exit 0
fi

# Bare #123 would resolve against this repository, so it points at upstream, as notes.sh does.
BODY="$(gh release view "$TAG" -R "$UPSTREAM_REPO" --json body -q .body |
  perl -pe 's{(^|[\s(])#(\d+)\b}{$1\[#$2\](https://github.com/abue-ammar/tinycast/pull/$2)}g')"
# This fork's builds are self-signed, so upstream's Developer ID / notarization entries would mislead.
BODY="$(sed '/<!-- tinycast:install -->/,$d' <<< "$BODY" | { grep -viE '^\s*[-*].*(developer id|notari[sz])' || true; })"

{
  echo "Beta of [Tinycast Rosebled Edition](https://github.com/$REPO#what-rosebled-adds): this fork's \`main\`,"
  echo "which already carries upstream [Tinycast Beta $VERSION](https://github.com/$UPSTREAM_REPO/releases/tag/$TAG),"
  echo "with [\`.space/patches\`](https://github.com/$REPO/tree/main/.space/patches) (from [sermelipharo/tinycast-space](https://github.com/sermelipharo/tinycast-space))"
  echo "and this fork's [\`.rosebled/patches\`](https://github.com/$REPO/tree/main/.rosebled/patches) on top."
  echo
  echo "$BODY"
  echo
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
