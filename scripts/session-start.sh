#!/usr/bin/env bash
# SessionStart hook for tixforge (matcher: compact|resume). After the
# conversation is compacted, the skill's SKILL.md is re-attached but a mode
# file read with Read (skills/dev/run.md, phase/*.md) may survive only as a summary. When a
# tixforge run is in progress here, this prints a reminder that Claude Code
# adds to the context: which run, its Status, and what to re-read.
# Prints nothing (and changes nothing) anywhere else.
set -u
here=$(cd "$(dirname "$0")" && pwd)
# shellcheck source=SCRIPTDIR/lib.sh
. "$here/lib.sh"

input=$(cat)
cwd=$(printf '%s' "$input" | sed -n 's/.*"cwd"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -1)
[ -n "$cwd" ] && [ -d "$cwd" ] && { cd "$cwd" || true; }

top=$(git rev-parse --show-toplevel 2> /dev/null) || exit 0
branch=$(git symbolic-ref --short -q HEAD 2> /dev/null || true)

# The run on this branch, or the runs with no branch yet.
# Remind of it when there is one; with several, the user says which.
runs=$(current_runs "$top" "$branch")
# A run on this branch hides the runs with no branch yet in current_runs.
# Compacting at another ticket's Plan gate while on this branch's run is
# possible, so add those runs too and let the user say which.
what="ブランチをまだ作っていない run"
if [ -n "$branch" ] && [ -n "$runs" ]; then
  early=$(current_runs "$top" "" | grep -vxF "$runs" || true)
  [ -z "$early" ] || {
    runs="$runs
$early"
    what="今のブランチの run と、ブランチをまだ作っていない run"
  }
fi
run=""
[ -n "$runs" ] && [ "$(printf '%s\n' "$runs" | wc -l)" -eq 1 ] && run=$runs
if [ -z "$run" ] && [ -n "$runs" ]; then
  ids=$(printf '%s\n' "$runs" | while IFS= read -r f; do
    d=${f%/state.md}
    printf '%s ' "${d##*/}"
  done)
  cat << EOF
[tixforge] この作業ディレクトリには進行中の run が複数あります（${ids% }。${what}）。会話が要約・再開されたため、どの run を進めていたかをユーザーに確認し、その run の状態ファイル（.tixforge/<id>/state.md）と次を Read し直してください:
- ${here%/scripts}/skills/dev/run.md
- ${here%/scripts}/references/common.md
EOF
  exit 0
fi
[ -n "$run" ] || exit 0

id=${run%/state.md}
id=${id##*/}
st=$(field "$run" Status)
# The file of the phase in Status (run.md, "フェーズの手順").
extra=""
case "$st" in
  pr:awaiting-approval) extra="
- ${here%/scripts}/skills/dev/pr.md
- ${here%/scripts}/skills/dev/pr/create.md" ;;
  pr:awaiting-review | pr:ready-to-merge) extra="
- ${here%/scripts}/skills/dev/pr.md
- ${here%/scripts}/skills/dev/pr/follow.md" ;;
  pr:*) extra="
- ${here%/scripts}/skills/dev/pr.md
- ${here%/scripts}/skills/dev/pr/create.md
- ${here%/scripts}/skills/dev/pr/follow.md" ;;
  research:* | approach:* | plan:* | implement:* | review:*) extra="
- ${here%/scripts}/skills/dev/phase/${st%%:*}.md" ;;
esac
cat << EOF
[tixforge] この作業ディレクトリでは /tixforge:dev の run ${id} が進行中です（Status: $(field "$run" Status)、Branch: $(field "$run" Branch)）。
会話が要約・再開されたため、手順書の細部が失われている可能性があります。tixforge の作業を続ける前に、次を Read し直してください:
- ${here%/scripts}/skills/dev/run.md${extra}
- ${here%/scripts}/references/common.md
- ${run#$top/}
EOF
exit 0
