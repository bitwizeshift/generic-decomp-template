#!/usr/bin/env bash
#
# Runs the Ghidra headless analyzer (support/analyzeHeadless) inside the
# container. The repository is mounted at /workspace, so reference project and
# import paths relative to it (e.g. ghidra-projects as the project location).
#
# Usage: scripts/ghidra-headless.sh <project-location> <project-name> [options...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

ghidra::exec /opt/ghidra/support/analyzeHeadless "${@}"
