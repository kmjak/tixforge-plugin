#!/usr/bin/env bash
# Writes an issue fixture for the gh stub (tests/gh-stub.sh), in the shape
# the stub reads: $GH_DIR/issue-<n>.json. Used by the script tests
# (tests/scripts/lib.sh, issue) and the plugin evals (evals/lib.sh).
#
#   gh-issue.sh <n> <title> <body-file> [state] [reason] [labels-json]
#     state OPEN (default) or CLOSED, reason the stateReason, labels a JSON
#     array such as [{"name":"tixforge:todo"}] (default []).
set -eu
jq -n --arg t "$2" --rawfile b "$3" --arg s "${4:-OPEN}" --arg r "${5:-}" --argjson l "${6:-[]}" \
  '{title: $t, body: $b, state: $s, stateReason: $r, labels: $l, assignees: [], comments: [], closedByPullRequestsReferences: [], events: []}' \
  > "$GH_DIR/issue-$1.json"
