#!/usr/bin/env bash
#
# Generic helpers shared across the repository's scripts: repo-root resolution,
# logging, fatal errors, and command/engine lookup.
[[ -n "${__BFM_COMMON_SH:-}" ]] && return 0
readonly __BFM_COMMON_SH=1

# common::repo_root
#   Prints the absolute path to the repository root. Makes callers
#   position-independent regardless of the current working directory.
function common::repo_root {
  git rev-parse --show-toplevel
}

# common::log_info MESSAGE...
#   Writes an informational message to stderr.
function common::log_info {
  printf '[info] %s\n' "${*}" >&2
}

# common::log_warn MESSAGE...
#   Writes a warning to stderr.
function common::log_warn {
  printf '[warn] %s\n' "${*}" >&2
}

# common::log_error MESSAGE...
#   Writes an error to stderr.
function common::log_error {
  printf '[error] %s\n' "${*}" >&2
}

# common::die MESSAGE...
#   Logs an error and exits with a non-zero status.
function common::die {
  common::log_error "${@}"
  exit 1
}

# common::require_cmd COMMAND
#   Aborts with guidance when COMMAND is not available on PATH.
function common::require_cmd {
  local cmd="${1}"
  command -v "${cmd}" >/dev/null 2>&1 ||
    common::die "required command not found: '${cmd}'"
}

# common::container_engine
#   Prints the container engine to use. Defaults to 'docker'; override via the
#   CONTAINER_ENGINE environment variable (e.g. 'podman').
function common::container_engine {
  printf '%s' "${CONTAINER_ENGINE:-docker}"
}
