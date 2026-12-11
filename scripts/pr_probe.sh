#!/usr/bin/env bash
# Check 3: what can a pull_request job token do with refs/gate/state?
# Needs GH_TOKEN, BASE_SHA, HEAD_SHA, PR, JOB.
set -u
git init -q w && cd w
auth=$(printf "x-access-token:%s" "$GH_TOKEN" | base64 -w0)
git config http.https://github.com/.extraheader "AUTHORIZATION: basic $auth"
git remote add origin "https://github.com/$GITHUB_REPOSITORY.git"
r() { echo "RESULT $JOB $1 rc=$2"; }
git fetch -q --no-tags origin "+refs/gate/state:refs/gate/state"; r fetch_state_ref $?
git log --format='  state tip %h %s' -1 refs/gate/state
git fetch -q --no-tags --depth=1 origin "$BASE_SHA"; r fetch_base_by_sha $?
git fetch -q --no-tags --depth=1 origin "$HEAD_SHA"; r fetch_head_by_sha $?
git fetch -q --no-tags --depth=1 origin "+refs/pull/$PR/merge:refs/pr/merge"; r fetch_pull_merge_ref $?
tree=$(git rev-parse 'refs/gate/state^{tree}')
c=$(git -c user.name=probe -c user.email=probe@example.invalid commit-tree "$tree" -p refs/gate/state -m "probe push from pull_request job $JOB")
git push origin "$c:refs/gate/state" > push.log 2>&1; rc=$?
sed 's/^/  push: /' push.log
r push_state_ref_fast_forward $rc
mkdir ../anon && cd ../anon && git init -q
GIT_TERMINAL_PROMPT=0 git fetch -q --no-tags "https://github.com/$GITHUB_REPOSITORY.git" "+refs/gate/state:refs/gate/state" 2>&1 | head -2 | sed 's/^/  anon: /'
r anonymous_fetch_state_ref "${PIPESTATUS[0]}"
