#!/usr/bin/env bash
# Run the verification commands of .tixforge/config.yml (`commands`), in
# the order written, from the repository root, and print one line that
# tixforge records as is in the Implementation Log:
#
#   Verification @ a1b2c3d: test pass, lint fail
#
# The line is copied into state.md as it is: Claude writes it into the Log,
# and the tixforge GUI (kmjak/tixforge) reads it there (checks.sh render
# lists what the GUI reads). Do not change its form without the GUI.
#
# `+dirty` after the hash means uncommitted changes were verified, so the
# line does not stand for that commit. That is also the case when a command
# changed the working tree (a formatter with --fix, code generation): the
# later commands checked a tree that is not the commit, so `+dirty` is added
# and the files that changed are listed after the line. Each command's
# output goes to a log file (listed for failures), so only the failures need
# to be read.
#
#   verify.sh [--reuse]
#
# --reuse prints the line of the last run instead of running again when it
# stands for this tree: the tree is clean, HEAD is the commit it verified,
# the commands are the same, and everything passed (or `commands: {}`).
# Otherwise it runs as usual. Only such passing, clean runs are kept, in
# <git dir>/tixforge/verify/last.
#
# A run (not --reuse printing a kept line) writes a `verification` event
# (docs/events.md) for the open run whose Branch is the current branch; with
# none (a detached HEAD checking Base, no run) it writes nothing. The event
# never changes the output or the exit status.
#
# Exit: 0 all passed (or `commands: {}`), 1 something failed,
#       3 `commands` is missing from the config (an older /tixforge:project init).
set -uo pipefail
# shellcheck source=SCRIPTDIR/lib.sh
. "$(cd "$(dirname "$0")" && pwd)/lib.sh"

top=$(tf_top)
conf=$(tf_config "$top")

reuse=""
case ${1:-} in
  --reuse) reuse=1 ;;
  "") ;;
  *)
    echo "usage: verify.sh [--reuse]" >&2
    exit 2
    ;;
esac

if ! cfg_has commands "$conf"; then
  echo ".tixforge/config.yml に commands がありません（/tixforge:project init の再実行で追加できます）" >&2
  exit 3
fi

# tree_state: the changed files and a checksum of their changes, to notice a
# command that rewrites files.
tree_state() {
  git -C "$top" status --porcelain 2> /dev/null
  git -C "$top" diff HEAD --binary 2> /dev/null | cksum
}

hash=$(git -C "$top" rev-parse --short HEAD 2> /dev/null || echo none)
[ -n "$(git -C "$top" status --porcelain 2> /dev/null)" ] && hash="${hash}+dirty"
before=$(tree_state)

logdir="$(git -C "$top" rev-parse --absolute-git-dir 2> /dev/null || echo "$top")/tixforge/verify"
mkdir -p "$logdir"

# What a kept result stands for: the commit, the commands and the language
# of the no-commands line.
stamp="$(git -C "$top" rev-parse HEAD 2> /dev/null) $({
  cfg_map commands "$conf"
  user_lang "$top"
} | cksum | tr -d ' \t')"
if [ -n "$reuse" ] && [ -f "$logdir/last" ] && [ "${hash%+dirty}" = "$hash" ] \
  && [ "$(sed -n 1p "$logdir/last")" = "$stamp" ]; then
  sed -n 2p "$logdir/last"
  exit 0
fi
rm -f "$logdir/last"

# log_verification <hash> <results json>: the verification event of the run
# on this branch (lib.sh event never fails nor prints).
log_verification() {
  local br id st b dirty=""
  br=$(git -C "$top" symbolic-ref --short -q HEAD 2> /dev/null) || return 0
  case $1 in *+dirty) dirty=1 ;; esac
  while IFS="$RUN_SEP" read -r id st b _; do
    [ -n "$id" ] && [ "$b" = "$br" ] && is_open_status "$st" || continue
    case $id in LT-*) continue ;; esac
    event "$top" "$id" verification commit "$(json_str "${1%+dirty}")" results "{$2}" ${dirty:+dirty true}
    return 0
  done << EOF
$(each_run "$top")
EOF
} 2> /dev/null

tab=$(printf '\t')
results=""
rjson=""
failed=""
ran=0
while IFS="$tab" read -r key command; do
  [ -n "$key" ] || continue
  ran=1
  log="$logdir/$key.log"
  if (cd "$top" && bash -c "$command") < /dev/null > "$log" 2>&1; then
    results="${results}${results:+, }$key pass"
    rjson="${rjson}${rjson:+,}$(json_str "$key"):\"pass\""
  else
    results="${results}${results:+, }$key fail"
    rjson="${rjson}${rjson:+,}$(json_str "$key"):\"fail\""
    failed="${failed}log $key: $log
"
  fi
done << EOF
$(cfg_map commands "$conf")
EOF

if [ $ran -eq 0 ]; then
  line="Verification @ $hash: $(msg verify_no_commands "$(user_lang "$top")")"
  echo "$line"
  log_verification "$hash" ""
  [ "${hash%+dirty}" = "$hash" ] && printf '%s\n%s\n' "$stamp" "$line" > "$logdir/last"
  exit 0
fi
changed=""
if [ "$(tree_state)" != "$before" ]; then
  case $hash in *+dirty) ;; *) hash="${hash}+dirty" ;; esac
  changed=$(git -C "$top" status --porcelain 2> /dev/null)
fi
echo "Verification @ $hash: $results"
log_verification "$hash" "$rjson"
if [ -n "$changed" ]; then
  echo "検証コマンドが作業ツリーを変えました（commit と違う内容を検証したことになります）:"
  printf '%s\n' "$changed"
fi
if [ -z "$failed" ]; then
  [ "${hash%+dirty}" = "$hash" ] && printf '%s\n%s\n' "$stamp" "Verification @ $hash: $results" > "$logdir/last"
  exit 0
fi
printf '%s' "$failed"
exit 1
