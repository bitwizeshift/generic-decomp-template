#!/usr/bin/env bash
#
# Manages the macOS XQuartz -> TCP bridge used to forward the Ghidra GUI out of
# the container. The Ghidra GUI scripts start this automatically; run it by hand
# to start/stop/inspect the bridge.
#
# Usage: scripts/macos-xquartz-bridge.sh [start|stop|status]
#   start   (default) authorize local X clients and start the bridge if needed
#   stop    stop the bridge and remove its pidfile
#   status  report whether the bridge is listening
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/common.sh
source "${REPO_ROOT}/scripts/lib/common.sh"
# shellcheck source=scripts/lib/xquartz.sh
source "${REPO_ROOT}/scripts/lib/xquartz.sh"

# main [SUBCOMMAND]
#   Dispatches to the requested bridge action (defaults to 'start').
function main {
  [[ "$(uname -s)" == "Darwin" ]] ||
    common::die "this helper is macOS-only; on Linux/WSL the X socket is used directly"

  local subcommand="${1:-start}"
  case "${subcommand}" in
    start)
      xquartz::ensure_bridge
      common::log_info "Bridge ready on ${XQUARTZ_BRIDGE_BIND}:${XQUARTZ_BRIDGE_PORT} (DISPLAY=host.docker.internal:$(xquartz::display_number))"
      ;;
    stop)
      xquartz::stop_bridge
      ;;
    status)
      if xquartz::is_listening; then
        common::log_info "Bridge is listening on ${XQUARTZ_BRIDGE_BIND}:${XQUARTZ_BRIDGE_PORT}"
      else
        common::log_info "Bridge is not running"
        exit 1
      fi
      ;;
    *)
      common::die "usage: $(basename "${0}") [start|stop|status]"
      ;;
  esac
}

main "${@}"
