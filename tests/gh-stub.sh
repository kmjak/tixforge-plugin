#!/usr/bin/env bash
# A stand-in for gh: answers from the JSON fixtures in $GH_DIR and records
# every call in $GH_DIR/calls. tests/scripts/lib.sh (use_gh_stub) puts it
# first on PATH as gh; the fixtures are made by its issue helper.
#   issue-<n>.json  an issue (or a PR when it has pull_request), its events
#   prs.json  pr-view.json  issues.json  labels
# GH_FAIL_PRVIEW, GH_FAIL_ISSUES, GH_FAIL_USER, GH_NO_AUTH make a call fail;
# GH_LOGIN is the user (default: me).
printf '%s\n' "$*" >> "$GH_DIR/calls"
jqf=""
args=()
while [ $# -gt 0 ]; do
  case $1 in
    --jq)
      jqf=$2
      shift 2
      ;;
    --json) shift 2 ;;
    *)
      args+=("$1")
      shift
      ;;
  esac
done
set -- "${args[@]}"
# Without --jq, print the JSON as it is (gh prints a table; the tests and
# evals only need the content).
[ -n "$jqf" ] || jqf=.
case "$1 $2" in
  "issue view") jq -r "$jqf" "$GH_DIR/issue-$3.json" ;;
  "pr list") jq -r "$jqf" "$GH_DIR/prs.json" 2> /dev/null || jq -rn "[] | $jqf" ;;
  "pr view")
    [ -z "${GH_FAIL_PRVIEW:-}" ] || exit 1
    jq -r "$jqf" "$GH_DIR/pr-view.json" 2> /dev/null || jq -rn "{comments: []} | $jqf"
    ;;
  "issue list")
    [ -z "${GH_FAIL_ISSUES:-}" ] || {
      echo "${GH_FAIL_ISSUES}" >&2
      exit 1
    }
    printf '%s\n' "$*" | grep -q -- 'label:"tixforge:todo","tixforge:in-progress","tixforge:in-review","tixforge:merged"' || {
      echo "stub gh: issue list without the label search" >&2
      exit 1
    }
    jq -r "$jqf" "$GH_DIR/issues.json" 2> /dev/null || jq -rn "[] | $jqf"
    ;;
  "api user")
    [ -z "${GH_FAIL_USER:-}" ] || {
      echo "${GH_FAIL_USER}" >&2
      exit 1
    }
    echo "${GH_LOGIN:-me}"
    ;;
  "api repos/"*) # .../issues/<n>: an issue, or a PR when the fixture has pull_request; .../issues/<n>/events
    case $2 in
      */events)
        n=${2%/events}
        n=${n##*/}
        jq -r "(.events // []) | $jqf" "$GH_DIR/issue-$n.json"
        ;;
      *)
        f="$GH_DIR/issue-${2##*/}.json"
        if [ -f "$f" ]; then
          jq -r "$jqf" "$f"
        else
          echo "gh: Not Found (HTTP 404)" >&2
          exit 1
        fi
        ;;
    esac
    ;;
  "auth status") [ -z "${GH_NO_AUTH:-}" ] ;;
  "repo view") echo o/r ;;
  "label list") cat "$GH_DIR/labels" 2> /dev/null || true ;;
  "label create") echo "$3" >> "$GH_DIR/labels" ;;
  "issue comment")
    n=$3
    shift 3
    while [ $# -gt 0 ]; do
      case $1 in
        --body-file)
          jq --rawfile b "$2" '.comments += [{body: $b}]' "$GH_DIR/issue-$n.json" > "$GH_DIR/t" && mv "$GH_DIR/t" "$GH_DIR/issue-$n.json"
          shift 2
          ;;
        *) shift ;;
      esac
    done
    ;;
  "issue create")
    echo "https://github.com/o/r/issues/42"
    ;;
  "issue edit")
    n=$3
    shift 3
    while [ $# -gt 0 ]; do
      case $1 in
        --body-file)
          jq --rawfile b "$2" '.body = $b' "$GH_DIR/issue-$n.json" > "$GH_DIR/t" && mv "$GH_DIR/t" "$GH_DIR/issue-$n.json"
          shift 2
          ;;
        --title)
          jq --arg t "$2" '.title = $t' "$GH_DIR/issue-$n.json" > "$GH_DIR/t" && mv "$GH_DIR/t" "$GH_DIR/issue-$n.json"
          shift 2
          ;;
        --remove-label)
          jq --arg l "$2" '.labels |= map(select(.name != $l))' "$GH_DIR/issue-$n.json" > "$GH_DIR/t" && mv "$GH_DIR/t" "$GH_DIR/issue-$n.json"
          shift 2
          ;;
        *) shift ;;
      esac
    done
    ;;
  *)
    echo "stub gh: unexpected $*" >&2
    exit 1
    ;;
esac
