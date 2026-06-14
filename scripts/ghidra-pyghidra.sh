#!/usr/bin/env bash
#
# Runs Ghidra via the native CPython PyGhidra launcher (support/pyghidraRun)
# inside the container. Arguments pass through to pyghidraRun.
#
# Usage: scripts/ghidra-pyghidra.sh [pyghidraRun args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

ghidra::exec /opt/ghidra/support/pyghidraRun "${@}"
