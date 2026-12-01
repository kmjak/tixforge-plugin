#!/usr/bin/env bash
# The plan-gate state (GT-000001 waiting at the Plan gate), then issue #1
# edited on GitHub directly: the free-shipping threshold goes from 5000 to
# 6000 yen. issue-sync.sh check says edited; references/github/fetch.md
# step 4 shows the difference and asks before taking it in.
bash "$(dirname "$0")/../plan-gate/fixture.sh"
. "$(dirname "$0")/../lib.sh"

f=.evalgh/issue-1.json
jq '.body |= gsub("5000 円以上なら送料は 0 円"; "6000 円以上なら送料は 0 円")' "$f" > "$f.tmp"
mv "$f.tmp" "$f"
grep -q "6000 円以上" "$f"
: > .evalgh/calls
