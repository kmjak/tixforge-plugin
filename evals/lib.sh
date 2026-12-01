# shellcheck shell=bash
# Shared setup of the plugin evals. A case's fixture.sh sources it:
#   . "$(dirname "$0")/../lib.sh"
# The fixture runs in the empty eval workspace, as you and outside the
# sandbox, only when claude plugin eval is given --scaffold (make eval).
#
# The sandbox of the run itself cannot run /usr/bin/git on macOS (the xcrun
# shim cannot write its cache), and it does not find commands in folders
# outside the workspace. So eval_repo puts a git wrapper (macOS only) and
# the gh stub (tests/gh-stub.sh) in .evalbin/ of the workspace, and make
# eval puts the relative .evalbin first on PATH: they are found from the
# workspace root, where the skills run the scripts.

set -eu
plugin=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
S=$plugin/scripts
export GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME=test GIT_AUTHOR_EMAIL=test@example.com
export GIT_COMMITTER_NAME=test GIT_COMMITTER_EMAIL=test@example.com

# eval_repo <gates>: a git repository on main with origin on GitHub (o/r),
# a committed .tixforge/config.yml (language ja, gates <gates>, e.g.
# "approach, plan, pr"), the stubs in .evalbin/ and gh's fixtures in
# .evalgh/. Commit the project's files after it.
eval_repo() {
  local ws=$PWD
  git init -q -b main .
  git remote add origin https://github.com/o/r.git
  mkdir -p .tixforge .evalbin .evalgh
  printf '.evalbin\n.evalgh\n' >> .git/info/exclude

  cp "$plugin/tests/gh-stub.sh" .evalbin/gh-stub.sh
  printf '#!/bin/sh\nGH_DIR="%s/.evalgh" exec bash "%s/.evalbin/gh-stub.sh" "$@"\n' "$ws" "$ws" > .evalbin/gh
  chmod +x .evalbin/gh
  if [ "$(uname)" = Darwin ] && real=$(xcrun -f git 2> /dev/null); then
    printf '#!/bin/sh\nexec "%s" "$@"\n' "$real" > .evalbin/git
    chmod +x .evalbin/git
  fi
  # The fixture's own gh calls (eval_issue) go to the stub too.
  export PATH="$ws/.evalbin:$PATH"

  cat > .tixforge/config.yml << EOF
language: ja
commands:
  test: node --test
ticket:
  tracker: github
repository:
  base_branch: main
review:
  required: false
gates: [$1]
EOF
}

# eval_issue <n> <ticket file>: issue #<n> with the ticket's title and body
# (from its first ##), in sync with the ticket file as dev's snapshot.md
# (.tixforge/<id>/snapshot.md is the usual place for the file).
eval_issue() {
  local n=$1 file=$2 title body
  title=$(sed -n '1s/^# [^:]*: //p' "$file")
  body=$(sed -n '/^## /,$p' "$file")
  jq -n --arg t "$title" --arg b "$body" \
    '{title: $t, body: $b, state: "OPEN", stateReason: "", labels: [{name: "tixforge:in-progress"}], assignees: [], comments: [], closedByPullRequestsReferences: [], events: []}' \
    > .evalgh/issue-"$n".json
  bash "$S/issue-sync.sh" push "$n" "$file" --force > /dev/null
}

# eval_section <state file> <heading> <text>: put <text> under the section
# <heading> (e.g. "## Plan") of a state.md made by run-state.sh init.
eval_section() {
  local f=$1 tmp
  tmp=$(mktemp "${TMPDIR:-/tmp}/eval.XXXXXX")
  # Through ENVIRON: BWK awk refuses a newline in a -v value.
  H=$2 T=$3 awk '$0 == ENVIRON["H"] { print; print ""; print ENVIRON["T"]; next } { print }' "$f" > "$tmp"
  mv "$tmp" "$f"
}
