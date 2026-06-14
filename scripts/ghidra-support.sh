#!/usr/bin/env bash
#
# Generic escape hatch: runs any tool under Ghidra's support/ directory inside
# the container (e.g. launch.sh, convertStorage). Use the dedicated wrappers for
# the common tools; this exists for the rest.
#
# Usage: scripts/ghidra-support.sh <support-tool> [args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

[[ ${#} -ge 1 ]] || common::die "usage: $(basename "${0}") <support-tool> [args...]"
readonly TOOL="${1}"
shift

ghidra::exec "/opt/ghidra/support/${TOOL}" "${@}"
