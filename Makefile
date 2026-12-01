# make check: everything CI checks, on this machine. Run it before a PR.
# Tools: shellcheck, shfmt, actionlint, zizmor, editorconfig-checker, jq
# (brew install shellcheck shfmt actionlint zizmor editorconfig-checker jq).
# The versions CI uses are in .github/workflows/test.yml.

# Tracked and new (untracked, not ignored) scripts; a deleted one is left out.
SH := $(wildcard $(shell git ls-files --cached --others --exclude-standard '*.sh'))
WORKFLOWS := $(wildcard .github/workflows/*.yml) $(wildcard templates/github/*.yml)
SUITES := guard json-get scripts plugin

.PHONY: check lint fmt test test-bash32 validate eval

check: lint test test-bash32 validate

lint:
	shellcheck -S warning $(SH)
	shfmt -d $(SH)
	actionlint $(WORKFLOWS)
	zizmor --offline --quiet $(WORKFLOWS)
	editorconfig-checker

fmt:
	shfmt -w $(SH)

test:
	@for s in $(SUITES); do bash tests/$$s.test.sh || exit 1; done

# macOS ships bash 3.2 as /bin/bash; the scripts must run in it.
test-bash32:
	@if [ "$$(uname)" = Darwin ]; then \
		for s in $(SUITES); do /bin/bash tests/$$s.test.sh || exit 1; done; \
	else echo "test-bash32: not macOS, skipped (CI runs it on macos-latest)"; fi

validate:
	@if command -v claude > /dev/null; then \
	claude plugin validate . && \
	claude plugin validate --json . | jq -e '[.. | strings | select(test("error TS[0-9]"))] | length == 0' > /dev/null \
	|| { echo "validate: the mod has type errors (above)"; exit 1; }; \
	claude plugin test .; \
	else echo "validate: claude not found, skipped"; fi

# The plugin evals (evals/): Claude runs the skills in a sandbox and graders
# score what it did. It uses your Claude credentials and costs money, so
# make check leaves it out. EVAL adds options, e.g.
#   make eval EVAL="--case plan-gate --runs 1"
# .evalbin (relative) holds the git wrapper and the gh stub each case's
# fixture puts in its workspace (evals/lib.sh says why).
EVAL_MAX_USD ?= 10
eval:
	PATH=.evalbin:$$PATH claude plugin eval . --scaffold --trust-plugin --ablation none \
		--no-publish --max-cost-usd $(EVAL_MAX_USD) --allow-tools Bash Edit Write $(EVAL)
