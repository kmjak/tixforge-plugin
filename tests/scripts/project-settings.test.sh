#!/usr/bin/env bash
# Tests of project-settings.sh (tests/scripts/lib.sh sets up).
set -u
# shellcheck source=tests/scripts/lib.sh
. "$(dirname "$0")/lib.sh"

ps() { bash "$scripts/project-settings.sh" "$@"; }
sf=.claude/settings.json
install="install: claude plugin install tixforge@tixforge --scope project"

# --- no file ------------------------------------------------------------------
section="project-settings.sh no file"
out=$(ps check)
eq 0 $? "check exits 0"
has "file: none" "$out" "file none"
has "marketplace: missing" "$out" "marketplace missing"
has "plugin: missing" "$out" "plugin missing"
has "$install" "$out" "install line"
[ ! -e .claude ] && ok || ng "check writes nothing"

out=$(ps apply)
eq 0 $? "apply exits 0"
has "added: extraKnownMarketplaces.tixforge" "$out" "adds the marketplace"
has "added: enabledPlugins.tixforge@tixforge" "$out" "adds the plugin"
has "marketplace: same" "$out" "then same"
has "plugin: on" "$out" "then on"
eq "github kmjak/tixforge-plugin true" "$(jq -r '"\(.extraKnownMarketplaces.tixforge.source.source) \(.extraKnownMarketplaces.tixforge.source.repo) \(.enabledPlugins["tixforge@tixforge"])"' "$sf")" "written as Claude Code reads it"

# --- again: nothing to add ----------------------------------------------------
section="project-settings.sh again"
before=$(cat "$sf")
out=$(ps apply)
has "added: none" "$out" "nothing added"
eq "$before" "$(cat "$sf")" "file unchanged"

# --- other keys are kept ------------------------------------------------------
section="project-settings.sh keeps other keys"
cat > "$sf" << 'EOF'
{
  "permissions": { "deny": ["Read(./.env)"] },
  "enabledPlugins": { "other@market": true },
  "extraKnownMarketplaces": { "market": { "source": { "source": "github", "repo": "o/m" } } }
}
EOF
out=$(ps apply)
has "added: extraKnownMarketplaces.tixforge" "$out" "adds next to another marketplace"
eq 'Read(./.env) true o/m true' "$(jq -r '"\(.permissions.deny[0]) \(.enabledPlugins["other@market"]) \(.extraKnownMarketplaces.market.source.repo) \(.enabledPlugins["tixforge@tixforge"])"' "$sf")" "other keys kept"

# --- a different tixforge, or turned off on purpose ---------------------------
section="project-settings.sh leaves choices alone"
cat > "$sf" << 'EOF'
{
  "extraKnownMarketplaces": { "tixforge": { "source": { "source": "git", "url": "https://example.com/fork.git" } } },
  "enabledPlugins": { "tixforge@tixforge": false }
}
EOF
before=$(cat "$sf")
out=$(ps apply)
has "added: none" "$out" "adds nothing"
has "marketplace: other" "$out" "marketplace other"
has "plugin: off" "$out" "plugin off"
eq "$before" "$(cat "$sf")" "file unchanged"
printf '{ "extraKnownMarketplaces": { "tixforge": { "source": { "source": "github", "repo": "KMJAK/TixForge-Plugin" } } } }\n' > "$sf"
has "marketplace: same" "$(ps check)" "repo compared without case"

# --- invalid JSON -------------------------------------------------------------
section="project-settings.sh invalid"
printf '{ "permissions": { // a comment\n } }\n' > "$sf"
before=$(cat "$sf")
out=$(ps check)
eq 3 $? "check exits 3"
has "file: invalid" "$out" "check says invalid"
ps apply > /dev/null 2>&1
eq 3 $? "apply exits 3"
eq "$before" "$(cat "$sf")" "nothing written"
printf '[]\n' > "$sf"
ps check > /dev/null
eq 3 $? "not an object is invalid"

# --- usage and environment ----------------------------------------------------
section="project-settings.sh usage"
ps > /dev/null 2>&1
eq 2 $? "no command"
ps check extra > /dev/null 2>&1
eq 2 $? "extra argument"
(cd "$tmp" && bash "$scripts/project-settings.sh" check > /dev/null 2>&1)
eq 1 $? "outside a repository"
nojq="$tmp/nojq-bin"
mkdir -p "$nojq"
for c in bash git dirname sed grep cat; do ln -s "$(command -v "$c")" "$nojq/$c"; done
PATH="$nojq" "$nojq/bash" "$scripts/project-settings.sh" check > /dev/null 2>&1
eq 4 $? "no jq"

done_file
