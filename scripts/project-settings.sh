#!/usr/bin/env bash
# The project's shared Claude Code settings (.claude/settings.json, committed)
# that let a team use tixforge: the marketplace (extraKnownMarketplaces) and
# the plugin turned on (enabledPlugins). Claude Code registers the
# marketplace once a teammate trusts the folder; each teammate still
# installs the plugin once per clone (INSTALL below). Used by
# /tixforge:project init (init/create.md step 12) and update.
#
#   project-settings.sh check
#       file: none | ok | invalid
#       marketplace: missing | same | other     (other: "tixforge" points elsewhere)
#       plugin: missing | on | off              (off: set to false on purpose)
#       install: <the command each teammate runs once>
#   project-settings.sh apply
#     Adds what is missing and changes nothing that is there: other keys,
#     a "tixforge" marketplace pointing elsewhere, or the plugin set to
#     false. Prints one "added: <key>" line per addition (none: nothing
#     added), then the lines of check.
#
# Exit: 0 ok, 1 not in a git repository, 2 usage, 3 the file is not valid
#       JSON (nothing is written), 4 jq is missing.
set -uo pipefail
# shellcheck source=SCRIPTDIR/lib.sh
. "$(cd "$(dirname "$0")" && pwd)/lib.sh"

MARKET=tixforge
REPO=kmjak/tixforge-plugin
PLUGIN=tixforge@tixforge
INSTALL="claude plugin install $PLUGIN --scope project"

usage() {
  grep '^#   project-settings.sh' "$0" | sed 's/^#   //' >&2
  exit 2
}
top=$(git rev-parse --show-toplevel 2> /dev/null) || {
  echo "not in a git repository" >&2
  exit 1
}
command -v jq > /dev/null 2>&1 || {
  echo "jq がありません。インストールしてください（例：brew install jq）。" >&2
  exit 4
}
f="$top/.claude/settings.json"

# state: the check lines for the file as it is now.
state() {
  if [ ! -f "$f" ]; then
    printf 'file: none\nmarketplace: missing\nplugin: missing\n'
  elif ! jq -e 'type == "object"' "$f" > /dev/null 2>&1; then
    printf 'file: invalid\n'
    return
  else
    echo "file: ok"
    jq -r --arg m "$MARKET" --arg r "$REPO" --arg p "$PLUGIN" '
      .extraKnownMarketplaces[$m] as $e
      | (if ((.extraKnownMarketplaces // {}) | has($m)) | not then "missing"
         elif ($e.source.source == "github" and (($e.source.repo // "") | ascii_downcase) == ($r | ascii_downcase)) then "same"
         else "other" end) as $mk
      # has(), not //: a plugin set to false must not read as missing.
      | (if ((.enabledPlugins // {}) | has($p)) | not then "missing"
         elif .enabledPlugins[$p] == true then "on" else "off" end) as $pl
      | "marketplace: \($mk)\nplugin: \($pl)"' "$f"
  fi
  echo "install: $INSTALL"
}

case ${1:-} in
  check)
    [ $# -eq 1 ] || usage
    out=$(state)
    echo "$out"
    case $out in *"file: invalid"*) exit 3 ;; esac
    ;;
  apply)
    [ $# -eq 1 ] || usage
    out=$(state)
    case $out in *"file: invalid"*)
      echo "$out"
      echo ".claude/settings.json が JSON として読めません。直してからもう一度実行してください（何も書いていません）。" >&2
      exit 3
      ;;
    esac
    added=""
    case $out in *"marketplace: missing"*) added="$added extraKnownMarketplaces.$MARKET" ;; esac
    case $out in *"plugin: missing"*) added="$added enabledPlugins.$PLUGIN" ;; esac
    if [ -n "$added" ]; then
      mkdir -p "$top/.claude" || exit 1
      [ -f "$f" ] || echo '{}' > "$f"
      tmp=$(tf_mktemp) || exit 1
      jq --arg m "$MARKET" --arg r "$REPO" --arg p "$PLUGIN" '
        (if (.extraKnownMarketplaces // {}) | has($m) then .
         else .extraKnownMarketplaces[$m] = {source: {source: "github", repo: $r}} end)
        | (if (.enabledPlugins // {}) | has($p) then . else .enabledPlugins[$p] = true end)' "$f" > "$tmp" || {
        rm -f "$tmp"
        exit 3
      }
      cat "$tmp" > "$f"
      rm -f "$tmp"
      for a in $added; do echo "added: $a"; done
    else
      echo "added: none"
    fi
    state
    ;;
  *) usage ;;
esac
