#!/usr/bin/env bash
# Tests of all scripts (tests/scripts/lib.sh sets up).
set -u
# shellcheck source=tests/scripts/lib.sh
. "$(dirname "$0")/lib.sh"

# --- all scripts ------------------------------------------------------------
# "$var（" makes bash read the first byte of a multibyte character as part of
# the name (unbound variable under set -u, depending on the locale). Write
# ${var} before non-ASCII text.
section="all scripts"
bad=$(LC_ALL=C grep -nE '\$[A-Za-z_][A-Za-z0-9_]*[^ -~]' "$scripts"/*.sh || true)
eq "" "$bad" "no \$var directly followed by a non-ASCII character"

# macOS's mktemp without a template ignores TMPDIR and writes under
# /var/folders, which Claude Code's sandbox may refuse. Use tf_mktemp
# (lib.sh) or give a template.
bad=$(grep -nE '(^|[^_[:alnum:]])mktemp( |\)|$)' "$scripts"/*.sh | grep -v 'XXXXXX' | grep -vE '^[^:]*:[0-9]+:[[:space:]]*#' || true)
eq "" "$bad" "every mktemp has a template (tf_mktemp)"

# grep -q exits at the first match; the command before it in the pipe can
# then die of SIGPIPE, and under pipefail the whole pipe reads as "no match"
# (a CI flake of issue-label.sh setup). Send grep's output to /dev/null.
bad=$(grep -nE '\|[[:space:]]*grep[[:space:]]+-[A-Za-z]*q' "$scripts"/*.sh | grep -vE '^[^:]*:[0-9]+:[[:space:]]*#' || true)
eq "" "$bad" "no grep -q at the end of a pipe"

done_file
