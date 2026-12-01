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

# eval_repo <gates>: a git repository on main whose origin reads as GitHub
# (https://github.com/o/r.git) but is the bare repository .evalorigin/ in the
# workspace (url.insteadOf), so ls-remote, fetch and push work offline; a
# .tixforge/config.yml (language ja, gates <gates>, e.g. "approach, plan,
# pr"); the stubs in .evalbin/ and gh's fixtures in .evalgh/. Add the
# project's files, then eval_push.
eval_repo() {
  local ws=$PWD
  git init -q -b main .
  git init -q --bare -b main .evalorigin
  git remote add origin https://github.com/o/r.git
  git config url."$ws/.evalorigin".insteadOf https://github.com/o/r.git
  mkdir -p .tixforge .evalbin .evalgh
  printf '.evalbin\n.evalgh\n.evalorigin\n' >> .git/info/exclude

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

# eval_push: commit everything as the project's starting point and push
# main to origin.
eval_push() {
  git add -A
  git commit -q -m init
  git push -q origin main
}

# eval_issue <n> <ticket file> [labels-json]: issue #<n> with the ticket's
# title and body (from its first ##), in sync with the ticket file as dev's
# snapshot.md (.tixforge/<id>/snapshot.md is the usual place for the file).
# Labels default to a run in progress; [{"name":"tixforge:todo"}] for a
# ticket dev has not started.
eval_issue() {
  local n=$1 file=$2 labels=${3:-'[{"name":"tixforge:in-progress"}]'} body
  body=$(mktemp "${TMPDIR:-/tmp}/eval.XXXXXX")
  sed -n '/^## /,$p' "$file" > "$body"
  GH_DIR=$PWD/.evalgh bash "$plugin/tests/gh-issue.sh" "$n" "$(sed -n '1s/^# [^:]*: //p' "$file")" "$body" \
    OPEN "" "$labels"
  rm -f "$body"
  bash "$S/issue-sync.sh" push "$n" "$file" --force > /dev/null
}

# eval_section <state file> <heading> <text>: put <text> under the section
# <heading> (e.g. "## Plan") of a state.md made by run-state.sh init. Fails
# when there is no such heading.
eval_section() {
  local f=$1 tmp
  tmp=$(mktemp "${TMPDIR:-/tmp}/eval.XXXXXX")
  # Through ENVIRON: BWK awk refuses a newline in a -v value.
  H=$2 T=$3 awk '$0 == ENVIRON["H"] { print; print ""; print ENVIRON["T"]; found = 1; next } { print }
    END { exit !found }' "$f" > "$tmp" || {
    rm -f "$tmp"
    echo "eval_section: no \"$2\" in $f" >&2
    return 1
  }
  mv "$tmp" "$f"
}
