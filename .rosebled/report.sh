#!/bin/bash
# One open issue per blocked kind: `report.sh open <kind> <title> [<details>]` creates or comments,
# `report.sh close <kind>` closes it once a run goes through again. The title names the base and main
# it failed on, and the sync skips that exact combination until something changes.
set -euo pipefail
action="$1" kind="$2" label="rosebled-$2"
run="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY/actions/runs/$GITHUB_RUN_ID"
gh label create "$label" --color d93f0b --description "tinycast-rosebled automation" --force > /dev/null
num=$(gh issue list --label "$label" --state open --json number -q '.[0].number // empty')
if [ "$action" = open ]; then
  title="$3" details="${4:-}"
  if [ "$kind" = release ]; then
    body="$title — see [the run log]($run). A failure before *Publish release* changed nothing; one in it may have moved the tag or replaced some assets of the existing release (it is never deleted), so re-run once the cause is fixed."
  elif [ "$kind" = beta ]; then
    body="$title — see [the run log]($run). A failure before *Publish beta* changed nothing; one in it may have moved the tag or replaced some assets of the existing prerelease (it is never deleted), so re-run once the cause is fixed."
  else
    body="$title — see [the run log]($run). Nothing was pushed; \`main\` stays as it was until the patch in \`.rosebled/patches\` is fixed."
  fi
  [ -n "$details" ] && [ -s "$details" ] && body="$body"$'\n\n```\n'"$(tail -n 60 "$details")"$'\n```'
  if [ -n "$num" ]; then
    gh issue edit "$num" --title "$title" > /dev/null
    gh issue comment "$num" --body "$body"
  else
    gh issue create --title "$title" --label "$label" --body "$body"
  fi
elif [ -n "$num" ]; then
  gh issue close "$num" --comment "Went through in [this run]($run)."
fi
