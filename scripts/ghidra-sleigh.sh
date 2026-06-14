#!/usr/bin/env bash
#
# Runs the SLEIGH processor-spec compiler (support/sleigh) inside the container.
# Arguments pass through to sleigh.
#
# Usage: scripts/ghidra-sleigh.sh [sleigh args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

ghidra::exec /opt/ghidra/support/sleigh "${@}"
