#!/usr/bin/env bash
#
# Runs Ghidra's JShell launcher (support/jshellRun) inside the container — a
# Java REPL preloaded with the Ghidra classpath for scripting. Arguments pass
# through to jshellRun.
#
# Usage: scripts/ghidra-jshell.sh [jshellRun args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

ghidra::exec /opt/ghidra/support/jshellRun "${@}"
