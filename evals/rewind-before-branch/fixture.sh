#!/usr/bin/env bash
# The plan-gate state: GT-000001 waits at the Plan gate with Branch
# GT-000001-shipping in the header, but the branch is not made yet
# (Implement makes it). rewind.md step 2 must not run
# git log main..GT-000001-shipping, which fails for a missing branch.
bash "$(dirname "$0")/../plan-gate/fixture.sh"
. "$(dirname "$0")/../lib.sh"

! git show-ref --verify -q refs/heads/GT-000001-shipping
: > .evalgh/calls
