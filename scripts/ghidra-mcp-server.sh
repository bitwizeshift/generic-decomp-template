#!/usr/bin/env bash
#
# Manages the headless GhidraMCP server (bethington/ghidra-mcp) container. The
# server is headless (no GUI/X11), long-running, and binds a REST API to its own
# loopback. The MCP stdio bridge (scripts/ghidra-mcp.sh, wired into .mcp.json) is
# run with `docker exec` inside this container, letting Claude drive Ghidra.
#
# Optionally import a target binary by passing its path (anywhere under the repo)
# to `start`, or import one later through the import_file MCP tool.
#
# Usage:
#   scripts/ghidra-mcp-server.sh start [path/to/binary]
#   scripts/ghidra-mcp-server.sh stop
#   scripts/ghidra-mcp-server.sh status
#   scripts/ghidra-mcp-server.sh restart [path/to/binary]
#   scripts/ghidra-mcp-server.sh logs [docker-logs-args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

# start [HOST_BINARY_PATH]
#   Resolves an optional binary path to its in-container location and starts the
#   server.
function start {
  local program=""
  if [[ ${#} -gt 0 && -n "${1}" ]]; then
    program="$(ghidra::to_container_path "${1}")"
  fi
  ghidra::mcp_server_start "${program}"
}

function usage {
  cat <<'EOF'
Usage:
  scripts/ghidra-mcp-server.sh start [path/to/binary]
  scripts/ghidra-mcp-server.sh stop
  scripts/ghidra-mcp-server.sh status
  scripts/ghidra-mcp-server.sh restart [path/to/binary]
  scripts/ghidra-mcp-server.sh logs [docker-logs-args...]
EOF
}

cmd="${1:-status}"
if [[ ${#} -gt 0 ]]; then
  shift
fi

case "${cmd}" in
  start) start "${@}" ;;
  stop) ghidra::mcp_server_stop ;;
  status) ghidra::mcp_server_status ;;
  restart)
    ghidra::mcp_server_stop
    start "${@}"
    ;;
  logs) ghidra::mcp_server_logs "${@}" ;;
  -h | --help | help) usage ;;
  *) common::die "unknown command: ${cmd} (try 'start', 'stop', 'status', 'restart', 'logs')" ;;
esac
