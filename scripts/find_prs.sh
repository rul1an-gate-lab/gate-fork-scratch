#!/usr/bin/env bash
# Post-merge writer probe: for every first-parent main commit after SINCE, ask the
# API which PR it belongs to (commits/{sha}/pulls) and find that PR's hidden block
# comment. Needs GH_TOKEN, GITHUB_REPOSITORY, SINCE; run inside a git repo whose
# origin is set. Prints one line per main commit.
set -u
extra=""; [ -f "$(git rev-parse --git-dir)/shallow" ] && extra="--unshallow"   # a depth-1 start would hide the range
git fetch -q $extra --filter=blob:none origin "+refs/heads/main:refs/remotes/origin/main" "+refs/gate/state:refs/gate/state"
stated=$(git log --format='%(trailers:key=Main-Commit,valueonly,separator=)' refs/gate/state | sort -u)
printf '%-8s %-7s %-6s %-10s %-9s %-24s %s\n' commit parents state pulls committer verified block
for sha in $(git rev-list --reverse --first-parent "$SINCE..origin/main"); do
  has=no; grep -qx "$sha" <<<"$stated" && has=yes
  pulls=$(gh api "repos/$GITHUB_REPOSITORY/commits/$sha/pulls" --jq '[.[].number]|join(",")' 2>&1)
  meta=$(gh api "repos/$GITHUB_REPOSITORY/commits/$sha" --jq '[(.parents|length|tostring), .commit.committer.name, (.commit.verification.verified|tostring)+"/"+.commit.verification.reason]|join(" ")')
  block=-
  for n in ${pulls//,/ }; do
    b=$(gh api "repos/$GITHUB_REPOSITORY/issues/$n/comments" --jq '[.[]|select(.body|contains("<!-- gate-block"))|.id]|length')
    block="pr$n:$b"
  done
  set -- $meta
  printf '%-8s %-7s %-6s %-10s %-9s %-24s %s\n' "${sha:0:7}" "$1" "$has" "${pulls:-none}" "$2" "$3" "$block"
done
