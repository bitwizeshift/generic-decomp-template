#!/usr/bin/env bash
#
# Launches the Ghidra debugger GUI (support/ghidraDebug) inside the container,
# forwarding the display to the host over X11. Arguments pass through.
#
# Usage: scripts/ghidra-debug.sh [ghidraDebug args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

ghidra::exec_gui debug ghidra.GhidraRun "${@}"
