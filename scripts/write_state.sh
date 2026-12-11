#!/usr/bin/env bash
# Write one state commit to refs/gate/state from inside a git repo whose
# origin is already set up with the job's token.
#   MODE=normal  parent is the current state (fast-forward)
#   MODE=stale   parent is an older state or none (must be refused)
#   MODE=force   like stale, pushed with + (shows whether force is allowed)
set -u
: "${MODE:=normal}" "${MAIN_SHA:?}" "${GITHUB_RUN_ID:=local}"
if git fetch -q origin "+refs/gate/state:refs/gate/state" 2>fetch.err; then
  have=1
else
  have=0
  echo "no state ref yet: $(tr '\n' ' ' < fetch.err)"
fi
printf '{"main_commit":"%s","mode":"%s","run":"%s"}\n' "$MAIN_SHA" "$MODE" "$GITHUB_RUN_ID" > state.json
blob=$(git hash-object -w state.json)
tree=$(printf '100644 blob %s\tstate.json\n' "$blob" | git mktree)
parent=""
if [ "$have" = 1 ]; then
  case "$MODE" in
    normal) parent=$(git rev-parse refs/gate/state) ;;
    *) parent=$(git rev-parse -q --verify 'refs/gate/state^' || true) ;;
  esac
fi
msg=$(printf 'state for %s\n\nMain-Commit: %s\n' "$MAIN_SHA" "$MAIN_SHA")
if [ -n "$parent" ]; then
  commit=$(git -c user.name=state-bot -c user.email=state-bot@example.invalid commit-tree "$tree" -p "$parent" -m "$msg")
else
  commit=$(git -c user.name=state-bot -c user.email=state-bot@example.invalid commit-tree "$tree" -m "$msg")
fi
refspec="$commit:refs/gate/state"
if [ "$MODE" = force ]; then refspec="+$refspec"; fi
echo "mode=$MODE have_state=$have parent=${parent:-none} pushing $refspec"
git push origin "$refspec" > push.log 2>&1
rc=$?
sed 's/^/  push: /' push.log
echo "push exit code: $rc"
echo "RESULT mode=$MODE rc=$rc"
