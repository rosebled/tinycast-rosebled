#!/bin/bash
# One-off: makes rosebled/tinycast-rosebled a fork of abue-ammar/tinycast (docs/plans/raycast-extensions.md,
# "Repo parent"). GitHub can't reparent a fork, so a new fork takes over the name. The old repo must
# already be detached from sermelipharo's fork network.
#
# usage: move-repo.sh prepare   fork abue-ammar/tinycast as $NEXT; push main and every tag; copy every
#                               release with its assets (repairing a partial copy on a rerun); copy
#                               settings and labels; set secrets; disable every workflow, then enable Actions
#        move-repo.sh secrets   only the secrets (any of the three files below)
#        move-repo.sh swap      verify, then $OLD_NAME -> tinycast-rosebled-old (archived), $NEXT -> tinycast-rosebled
#        move-repo.sh verify    compares the two repos (works before and after the swap)
# Dry run unless RUN=1: every write is printed, not done. Secrets are set only from files:
#   P12_FILE, P12_PASSWORD_FILE   the Tinycast Cole Self-Signed identity and its export password
#   PUSH_TOKEN_FILE               ROSEBLED_PUSH_TOKEN (fine-grained: Contents + Workflows read/write on $NEXT)
# If GitHub lists no workflows on the fork while its Actions is off, prepare stops; ENABLE_THEN_DISABLE=1
# then enables Actions and disables every workflow at once (nothing is pushed meanwhile, so only a
# schedule could fire in those seconds).
set -euo pipefail
ORG=rosebled
OLD_NAME=tinycast-rosebled
NEXT_NAME=tinycast-rosebled-next
ARCHIVED_NAME=tinycast-rosebled-old
UPSTREAM=abue-ammar/tinycast
OLD="$ORG/$OLD_NAME" NEXT="$ORG/$NEXT_NAME"
cd "$(git rev-parse --show-toplevel)"

run() {
  if [ "${RUN:-}" = 1 ]; then "$@"; else printf 'would run:'; printf ' %q' "$@"; echo; fi
}
die() { echo "move-repo: $*" >&2; exit 1; }
say() { printf '\n== %s\n' "$*"; }
# The repository's real name; GitHub answers a renamed repo's old name with the new one.
canonical() { local n; n="$(gh api "repos/$1" --jq .full_name 2> /dev/null)" && echo "$n" || true; }

# $NEXT exists under exactly that name and is a fork of $UPSTREAM: never the live repo reached through a
# rename redirect after the swap, nor an unrelated repo that happens to have the name.
next_is_ours() {
  [ "$(canonical "$NEXT")" = "$NEXT" ] || return 1
  [ "$(gh api "repos/$NEXT" --jq '.parent.full_name // ""')" = "$UPSTREAM" ] ||
    die "$NEXT exists but is not a fork of $UPSTREAM"
}
require_next() { next_is_ours || die "$NEXT does not exist as itself (not created yet, or already swapped)"; }
# Before the swap, $OLD must still be the detached original, never the new fork.
require_old_original() {
  [ "$(canonical "$OLD")" = "$OLD" ] || die "$OLD not found"
  [ "$(gh api "repos/$OLD" --jq .fork)" = false ] || die "$OLD is a fork: not detached yet, or already swapped"
}

workflow_files() { git ls-tree --name-only refs/rosebled-move/main .github/workflows/ | grep -E '\.ya?ml$' | sort; }
# path<TAB>state for every workflow GitHub knows on $NEXT; fails when GitHub can't say.
next_workflows() { gh api --paginate "repos/$NEXT/actions/workflows" --jq '.workflows[] | [.path, .state] | @tsv' | sort; }
# Fails closed: an unreadable setting stops the script rather than reading as "off".
actions_enabled() {
  local on
  on="$(gh api "repos/$NEXT/actions/permissions" --jq .enabled)" || die "can't read Actions settings of $NEXT"
  [ "$on" = true ]
}

# Every workflow file of main is listed on $NEXT and none is active.
workflows_all_disabled() {
  local listed
  listed="$(next_workflows)" || return 1
  [ "$(cut -f1 <<< "$listed")" = "$(workflow_files)" ] || return 1
  ! cut -f2 <<< "$listed" | grep -qx active
}

# Turns Actions off on $NEXT and stops, saying whether turning it off worked.
actions_off_and_die() {
  if [ "${RUN:-}" != 1 ] || gh api -X PUT "repos/$NEXT/actions/permissions" -F enabled=false --silent; then
    die "$1; Actions turned off on $NEXT"
  fi
  die "$1; turning Actions off on $NEXT FAILED too: turn it off by hand (Settings → Actions)"
}

# Tries every workflow, then fails if any could not be disabled.
disable_all_workflows() {
  local path failed=0
  for path in $(workflow_files); do
    run gh workflow disable "${path##*/}" -R "$NEXT" || { echo "could not disable $path" >&2; failed=1; }
  done
  return $failed
}

prepare() {
  require_old_original
  # Read-only, also in a dry run: $OLD's main and tags, fresh, under refs/rosebled-move.
  git for-each-ref --format='%(refname)' refs/rosebled-move | xargs -r -n1 git update-ref -d
  git fetch -q --no-tags "https://github.com/$OLD.git" "+refs/heads/main:refs/rosebled-move/main" \
    "+refs/tags/*:refs/rosebled-move/tags/*"
  echo "main $(git rev-parse --short refs/rosebled-move/main), $(git for-each-ref refs/rosebled-move/tags | wc -l | tr -d ' ') tags, $(workflow_files | wc -l | tr -d ' ') workflows"

  say "fork $UPSTREAM as $NEXT"
  if next_is_ours; then
    echo "$NEXT already exists as a fork of $UPSTREAM"
  else
    [ -z "$(canonical "$NEXT")" ] || die "$NEXT redirects to $(canonical "$NEXT"); already swapped?"
    run gh api -X POST "repos/$UPSTREAM/forks" -f organization="$ORG" -f name="$NEXT_NAME" \
      -F default_branch_only=true --silent
    if [ "${RUN:-}" = 1 ]; then
      # The repo appears before GitHub has finished copying it; wait for its main too.
      for _ in $(seq 60); do next_is_ours && gh api "repos/$NEXT/commits/main" --silent 2> /dev/null && break; sleep 5; done
      next_is_ours && gh api "repos/$NEXT/commits/main" --silent || die "fork never finished copying"
      # Whatever the organization's default, Actions stays off until every workflow is disabled.
      gh api -X PUT "repos/$NEXT/actions/permissions" -F enabled=false
    else
      run gh api -X PUT "repos/$NEXT/actions/permissions" -F enabled=false
    fi
  fi
  local have_next=0
  [ "${RUN:-}" = 1 ] || next_is_ours && have_next=1

  # A new fork runs no workflows until Actions is enabled, so pushing main triggers nothing. On a rerun
  # with Actions on, a push would start rosebled-sync unless every workflow is already disabled.
  say "push main and every tag from $OLD"
  if [ "$have_next" = 1 ] && actions_enabled && ! workflows_all_disabled; then
    die "Actions is on for $NEXT and not every workflow is disabled; a push would run them"
  fi
  run git push -q --force "https://github.com/$NEXT.git" \
    "refs/rosebled-move/main:refs/heads/main" "+refs/rosebled-move/tags/*:refs/tags/*"
  # Tags the fork brought from upstream and $OLD never had would read as this fork's to its workflows.
  if [ "$have_next" = 1 ]; then
    extra="$(comm -13 <(git for-each-ref --format='%(refname)' refs/rosebled-move/tags | sed 's#^refs/rosebled-move/#refs/#' | sort) \
      <(git ls-remote --tags --refs "https://github.com/$NEXT.git" | cut -f2 | sort))"
    [ -z "$extra" ] || run git push -q "https://github.com/$NEXT.git" --delete $extra
  fi

  say "copy releases, oldest first"
  tmp="$(mktemp -d)"
  trap 'rm -rf "$tmp"' RETURN
  latest=""
  releases="$(gh release list -R "$OLD" -L 1000 --json tagName,name,isPrerelease,isLatest,isDraft,createdAt \
    --jq 'sort_by(.createdAt)[] | [.tagName, .name, .isPrerelease, .isLatest, .isDraft] | @tsv')"
  [ -n "$releases" ] || die "no releases read from $OLD"
  while IFS=$'\t' read -r tag name pre is_latest draft; do
    [ "$draft" = false ] || die "$tag is a draft on $OLD; publish or delete it first"
    [ "$is_latest" = true ] && latest="$tag"
    mkdir -p "$tmp/$tag/assets"
    # Byte for byte: --jq would add a newline that verify then sees as a different body.
    gh api "repos/$OLD/releases/tags/$tag" --jq '.body // "" | @base64' | base64 -d > "$tmp/$tag/notes.md"
    want="$(gh api "repos/$OLD/releases/tags/$tag" --jq '.assets[] | [.name, .digest] | @tsv' | sort)"
    echo "$tag: \"$name\"$([ "$pre" = true ] && echo ', prerelease'); assets: $(cut -f1 <<< "$want" | paste -sd' ' -)"
    have=""
    if [ "$have_next" = 1 ] && gh release view "$tag" -R "$NEXT" > /dev/null 2>&1; then
      have="$(gh api "repos/$NEXT/releases/tags/$tag" --jq '.assets[] | [.name, .digest] | @tsv' | sort)"
      flags=(--title "$name" --notes-file "$tmp/$tag/notes.md" --prerelease="$pre" --latest=false)
      run gh release edit "$tag" -R "$NEXT" "${flags[@]}"
    else
      flags=(--verify-tag --title "$name" --notes-file "$tmp/$tag/notes.md" --latest=false)
      [ "$pre" = true ] && flags+=(--prerelease)
      run gh release create "$tag" -R "$NEXT" "${flags[@]}"
    fi
    # Upload each asset missing or different on $NEXT, so a rerun repairs a partial copy.
    missing="$(comm -23 <(echo "$want") <(echo "$have") | cut -f1 | grep . || true)"
    for asset in $missing; do
      [ "${RUN:-}" = 1 ] && gh release download "$tag" -R "$OLD" -p "$asset" -D "$tmp/$tag/assets" --clobber
      run gh release upload "$tag" -R "$NEXT" "$tmp/$tag/assets/$asset" --clobber
    done
    stray="$(comm -13 <(cut -f1 <<< "$want") <(cut -f1 <<< "$have") | grep . || true)"
    for asset in $stray; do run gh release delete-asset "$tag" "$asset" -R "$NEXT" --yes; done
  done <<< "$releases"
  [ -n "$latest" ] && run gh release edit "$latest" -R "$NEXT" --latest

  say "settings and labels"
  desc="$(gh api "repos/$OLD" --jq .description)"
  home="$(gh api "repos/$OLD" --jq '.homepage // ""')"
  run gh repo edit "$NEXT" --description "$desc" --homepage "$home" \
    --enable-issues --enable-wiki --enable-projects --default-branch main
  run gh label clone "$OLD" -R "$NEXT" --force

  secrets

  # Every workflow disabled (the plan turns them on one at a time later); only then Actions on.
  say "workflows"
  if [ "$have_next" = 1 ] && workflows_all_disabled; then
    echo "every workflow is already disabled on $NEXT"
  elif [ "${RUN:-}" != 1 ] || { listed="$(next_workflows)" && [ "$(cut -f1 <<< "$listed")" = "$(workflow_files)" ]; }; then
    disable_all_workflows
  elif [ "${ENABLE_THEN_DISABLE:-}" = 1 ]; then
    run gh api -X PUT "repos/$NEXT/actions/permissions" -F enabled=true -f allowed_actions=all
    # Explicit exception to "no workflow ever enabled": a schedule could fire in these seconds.
    disable_all_workflows || actions_off_and_die "a workflow could not be disabled"
    [ "${RUN:-}" != 1 ] || workflows_all_disabled || actions_off_and_die "not every workflow is listed and disabled"
  else
    die "GitHub does not list all $(workflow_files | wc -l | tr -d ' ') workflows on $NEXT; Actions stays off. Rerun with ENABLE_THEN_DISABLE=1 to enable and disable at once."
  fi
  if [ "${RUN:-}" = 1 ]; then
    workflows_all_disabled || actions_off_and_die "workflows on $NEXT are not all listed and disabled"
  fi
  run gh api -X PUT "repos/$NEXT/actions/permissions" -F enabled=true -f allowed_actions=all
  if [ "${RUN:-}" = 1 ]; then workflows_all_disabled || actions_off_and_die "a workflow is active or missing after enabling Actions"; fi
}

# Each secret whose file is given; the push token can only be scoped to $NEXT once it exists.
secrets() {
  say "secrets"
  [ "${RUN:-}" != 1 ] || require_next
  local pairs=("SIGNING_P12_BASE64:${P12_FILE:-}" "SIGNING_P12_PASSWORD:${P12_PASSWORD_FILE:-}"
    "ROSEBLED_PUSH_TOKEN:${PUSH_TOKEN_FILE:-}")
  for pair in "${pairs[@]}"; do
    local name="${pair%%:*}" file="${pair#*:}"
    if [ -z "$file" ]; then echo "skipped $name (no file given); rerun: move-repo.sh secrets"; continue; fi
    [ -s "$file" ] || die "$file is empty"
    if [ "${RUN:-}" != 1 ]; then echo "would set $name on $NEXT from $file"; continue; fi
    if [ "$name" = SIGNING_P12_BASE64 ]; then base64 -i "$file" | tr -d '\n'; else tr -d '\n' < "$file"; fi |
      gh secret set "$name" -R "$NEXT"
  done
}

swap() {
  require_old_original
  require_next
  verify || die "verify failed; nothing renamed"
  say "swap names"
  run gh api -X PATCH "repos/$OLD" -f name="$ARCHIVED_NAME" --silent
  if ! run gh api -X PATCH "repos/$NEXT" -f name="$OLD_NAME" --silent; then
    echo "renaming $NEXT failed; putting $OLD_NAME back" >&2
    run gh api -X PATCH "repos/$ORG/$ARCHIVED_NAME" -f name="$OLD_NAME" --silent
    die "swap undone; $OLD is unchanged"
  fi
  run gh api -X PATCH "repos/$ORG/$ARCHIVED_NAME" \
    -f description="Archived 2026-12: moved to $OLD (now a fork of $UPSTREAM)" --silent
  run gh api -X PATCH "repos/$ORG/$ARCHIVED_NAME" -F archived=true --silent
  [ "${RUN:-}" != 1 ] || verify
}

verify() {
  local a="$OLD" b="$NEXT" bad=0
  # After the swap the new fork holds the name and the original is archived under ARCHIVED_NAME.
  if [ "$(gh api "repos/$OLD" --jq '.parent.full_name // ""')" = "$UPSTREAM" ]; then
    a="$ORG/$ARCHIVED_NAME" b="$OLD"
  fi
  say "verify $b against $a"
  [ "$(canonical "$b")" = "$b" ] || { echo "$b does not exist as itself" >&2; return 1; }
  [ "$(canonical "$a")" = "$a" ] || { echo "$a does not exist as itself" >&2; return 1; }
  # Each side read must succeed and say something; two failed reads never count as a match.
  read_both() { # label, command template with {} for the repo
    local x y
    x="$(eval "${2//\{\}/$a}")" && [ -n "$x" ] || { echo "FAIL $1: could not read $a"; bad=1; return; }
    y="$(eval "${2//\{\}/$b}")" || { echo "FAIL $1: could not read $b"; bad=1; return; }
    if [ "$x" = "$y" ]; then echo "ok   $1"; else echo "DIFF $1"; diff <(echo "$x") <(echo "$y") || true; bad=1; fi
  }
  local parent
  parent="$(gh api "repos/$b" --jq '.parent.full_name // ""')" || parent=""
  if [ "$parent" = "$UPSTREAM" ]; then echo "ok   parent is $UPSTREAM"; else echo "DIFF parent: '$parent'"; bad=1; fi
  read_both "main" 'gh api repos/{}/commits/main --jq .sha'
  read_both "releases (tag, title, prerelease, draft, notes)" \
    'gh api --paginate repos/{}/releases --jq ".[] | [.tag_name, .name, .prerelease, .draft, (.body // \"\" | @base64)] | @tsv" | sort'
  read_both "latest release" 'gh api repos/{}/releases/latest --jq .tag_name'
  read_both "release assets (tag, name, size, sha256)" \
    'gh api --paginate repos/{}/releases --jq ".[] | .tag_name as \$t | .assets[] | [\$t, .name, .size, .digest] | @tsv" | sort'
  read_both "every tag, same commit" \
    'gh api --paginate repos/{}/git/matching-refs/tags --jq ".[] | [.ref, .object.sha] | @tsv" | sort'
  read_both "secrets" 'gh secret list -R {} --json name --jq ".[].name" | sort'
  # swap rewrites the archived repo's description, so after it only the rest must match.
  if [ "$a" = "$OLD" ]; then
    read_both "issues, wiki, description, homepage" \
      'gh api repos/{} --jq "[.has_issues, .has_wiki, .description, (.homepage // \"\")] | @tsv"'
  else
    read_both "issues, wiki, homepage" 'gh api repos/{} --jq "[.has_issues, .has_wiki, (.homepage // \"\")] | @tsv"'
  fi
  local active
  if active="$(gh api --paginate "repos/$b/actions/workflows" --jq '.workflows[] | select(.state == "active") | .path')"; then
    if [ -z "$active" ]; then echo "ok   no workflow active on $b"; else echo "DIFF active on $b: $active"; bad=1; fi
  else
    echo "FAIL workflows: could not read $b"; bad=1
  fi
  return $bad
}

case "${1:-}" in
  prepare | secrets | swap | verify) "$1" ;;
  *) sed -n '6,17p' "$0"; exit 2 ;;
esac
