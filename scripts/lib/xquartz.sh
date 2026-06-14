#!/usr/bin/env bash
#
# Manages a macOS XQuartz -> TCP bridge. XQuartz exposes a unix-domain socket;
# containers (Docker Desktop / colima) reach the host over TCP. socat bridges
# the two so the container can use DISPLAY=host.docker.internal:<n>.
#
# The bridge binds to loopback by default: under colima the container's
# connection to host.docker.internal is delivered to the host's 127.0.0.1, so
# loopback both works and keeps the X server off the network.
[[ -n "${__BFM_XQUARTZ_SH:-}" ]] && return 0
readonly __BFM_XQUARTZ_SH=1

__BFM_XQUARTZ_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "${__BFM_XQUARTZ_LIB_DIR}/common.sh"

# TCP port the bridge listens on. Port 6000 corresponds to X display :0.
readonly XQUARTZ_BRIDGE_PORT="${XQUARTZ_BRIDGE_PORT:-6000}"
# Interface the bridge binds to (loopback by default; see header).
readonly XQUARTZ_BRIDGE_BIND="${XQUARTZ_BRIDGE_BIND:-127.0.0.1}"
readonly XQUARTZ_BRIDGE_PIDFILE="${XQUARTZ_BRIDGE_PIDFILE:-${TMPDIR:-/tmp}/bfm-xquartz-bridge.pid}"
readonly XQUARTZ_BRIDGE_LOG="${XQUARTZ_BRIDGE_LOG:-${TMPDIR:-/tmp}/bfm-xquartz-bridge.log}"

# xquartz::display_number
#   Prints the X display number served by the bridge (port - 6000).
function xquartz::display_number {
  printf '%s' "$(( XQUARTZ_BRIDGE_PORT - 6000 ))"
}

# xquartz::_socket_target
#   Prints the socat UNIX-CLIENT target for the running XQuartz server. Prefers
#   the colon-free /tmp/.X11-unix/X0 socket; falls back to the launchd socket in
#   ${DISPLAY}, escaping the ':' so socat treats it as part of the filename.
function xquartz::_socket_target {
  if [[ -S /tmp/.X11-unix/X0 ]]; then
    printf 'UNIX-CLIENT:/tmp/.X11-unix/X0'
  elif [[ -n "${DISPLAY:-}" && -S "${DISPLAY}" ]]; then
    printf 'UNIX-CLIENT:%s' "${DISPLAY//:/\\:}"
  else
    return 1
  fi
}

# xquartz::is_listening
#   Succeeds when something is already listening on the bridge port.
function xquartz::is_listening {
  lsof -nP -iTCP@"${XQUARTZ_BRIDGE_BIND}":"${XQUARTZ_BRIDGE_PORT}" 2>/dev/null |
    grep -qi listen
}

# xquartz::ensure_bridge
#   Authorizes local X clients and starts the socat bridge if it is not already
#   running. Idempotent: a no-op when the bridge is already up.
function xquartz::ensure_bridge {
  common::require_cmd xhost
  common::require_cmd socat
  if ! pgrep -i quartz >/dev/null 2>&1; then
    common::die "XQuartz is not running; start it with: open -a XQuartz"
  fi

  # The bridge connects to XQuartz over a local unix socket, so authorizing the
  # LOCAL family (not an INET address) is what grants the container access.
  xhost +local: >/dev/null 2>&1 ||
    common::log_warn "could not run 'xhost +local:'; XQuartz may reject the connection"

  if xquartz::is_listening; then
    return 0
  fi

  local target
  target="$(xquartz::_socket_target)" ||
    common::die "could not locate the XQuartz socket (is XQuartz running?)"

  common::log_info "Starting XQuartz bridge on ${XQUARTZ_BRIDGE_BIND}:${XQUARTZ_BRIDGE_PORT}"
  nohup socat \
    "TCP-LISTEN:${XQUARTZ_BRIDGE_PORT},reuseaddr,fork,bind=${XQUARTZ_BRIDGE_BIND}" \
    "${target}" >"${XQUARTZ_BRIDGE_LOG}" 2>&1 &
  printf '%s\n' "${!}" >"${XQUARTZ_BRIDGE_PIDFILE}"
  disown

  for _ in 1 2 3 4 5 6 7 8 9 10; do
    xquartz::is_listening && return 0
    sleep 0.2
  done
  common::die "XQuartz bridge failed to start; see ${XQUARTZ_BRIDGE_LOG}"
}

# xquartz::stop_bridge
#   Stops the bridge started by xquartz::ensure_bridge, if any.
function xquartz::stop_bridge {
  if [[ ! -f "${XQUARTZ_BRIDGE_PIDFILE}" ]]; then
    common::log_info "No XQuartz bridge pidfile at ${XQUARTZ_BRIDGE_PIDFILE}"
    return 0
  fi
  local pid
  pid="$(cat "${XQUARTZ_BRIDGE_PIDFILE}")"
  if [[ -n "${pid}" ]] && kill -0 "${pid}" 2>/dev/null; then
    kill "${pid}" 2>/dev/null &&
      common::log_info "Stopped XQuartz bridge (pid ${pid})"
  fi
  rm -f "${XQUARTZ_BRIDGE_PIDFILE}"
}
