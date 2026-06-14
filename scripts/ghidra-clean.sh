#!/usr/bin/env bash
#
# Runs Ghidra's project cleanup utility (support/ghidraClean) inside the
# container. Arguments pass through to ghidraClean.
#
# Usage: scripts/ghidra-clean.sh [ghidraClean args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

ghidra::exec /opt/ghidra/support/ghidraClean "${@}"
