#!/usr/bin/env bash
#
# Builds a standalone Ghidra JAR (support/buildGhidraJar) inside the container.
# Arguments pass through to buildGhidraJar.
#
# Usage: scripts/ghidra-build-jar.sh [buildGhidraJar args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

ghidra::exec /opt/ghidra/support/buildGhidraJar "${@}"
