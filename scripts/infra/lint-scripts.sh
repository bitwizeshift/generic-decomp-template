#!/usr/bin/env bash
#
# Lints every shell script under scripts/ with shellcheck, and formats-checks
# them with shfmt when it is available. Intended for local use and CI.
#
# Usage: scripts/lint.sh
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/common.sh
source "${REPO_ROOT}/scripts/lib/common.sh"

# main
#   Runs the available linters over the scripts tree.
function main {
  common::require_cmd shellcheck

  common::log_info "Running shellcheck"
  find "${REPO_ROOT}/scripts" -type f -name '*.sh' -print0 |
    xargs -0 shellcheck --shell=bash --external-sources

  if command -v shfmt >/dev/null 2>&1; then
    common::log_info "Running shfmt (diff check)"
    shfmt --diff --indent 2 "${REPO_ROOT}/scripts"
  else
    common::log_warn "shfmt not found; skipping format check"
  fi
}

main "${@}"
