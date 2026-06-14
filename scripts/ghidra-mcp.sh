#!/usr/bin/env bash
#
# MCP stdio bridge for GhidraMCP. Launched by Claude via .mcp.json; NOT meant to
# be run by hand. Runs bridge_mcp_ghidra.py with `docker exec` inside the running
# headless server container (attached over stdio), reaching the server's loopback
# REST API. Start the server first:
#
#   scripts/ghidra-mcp-server.sh start [path/to/binary]
#
# Usage (Claude): scripts/ghidra-mcp.sh
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/ghidra.sh
source "${REPO_ROOT}/scripts/lib/ghidra.sh"

ghidra::exec_mcp_bridge "${@}"
