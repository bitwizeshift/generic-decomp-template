#!/usr/bin/env bash
#
# Host X11 wiring for forwarding a container's GUI to the calling machine.
# Responsible only for display configuration; it knows nothing about Ghidra and
# is reusable for any X11 application.
#
# After calling display::configure, the array X11_DOCKER_ARGS holds the
# `docker run` arguments (DISPLAY env + socket mounts) for the detected host.
[[ -n "${__BFM_DISPLAY_SH:-}" ]] && return 0
readonly __BFM_DISPLAY_SH=1

__BFM_DISPLAY_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/common.sh
source "${__BFM_DISPLAY_LIB_DIR}/common.sh"
# shellcheck source=scripts/lib/xquartz.sh
source "${__BFM_DISPLAY_LIB_DIR}/xquartz.sh"

# Populated by display::configure; consumed by the GUI wrappers. Declared empty
# so it is always defined under `set -u`.
declare -a X11_DOCKER_ARGS=()

# display::detect_platform
#   Prints one of: macos | wsl | linux | unknown
function display::detect_platform {
  case "$(uname -s)" in
    Darwin) printf 'macos' ;;
    Linux)
      if grep -qiE 'microsoft|wsl' /proc/version 2>/dev/null; then
        printf 'wsl'
      else
        printf 'linux'
      fi
      ;;
    *) printf 'unknown' ;;
  esac
}

# display::_configure_macos
#   Ensures the XQuartz -> TCP bridge is running (XQuartz exposes only a unix
#   socket, which containers cannot reach), then targets it over
#   host.docker.internal.
function display::_configure_macos {
  xquartz::ensure_bridge
  X11_DOCKER_ARGS=( --env "DISPLAY=host.docker.internal:$(xquartz::display_number)" )
}

# display::_configure_linux
#   Forwards the host DISPLAY and bind-mounts the X11 socket (and the
#   XAUTHORITY cookie when present).
function display::_configure_linux {
  : "${DISPLAY:?DISPLAY is not set; is an X server running on the host?}"
  if command -v xhost >/dev/null 2>&1; then
    xhost +local: >/dev/null 2>&1 ||
      common::log_warn "could not run 'xhost +local:'; the container may be denied X access."
  fi
  X11_DOCKER_ARGS=(
    --env "DISPLAY=${DISPLAY}"
    --volume /tmp/.X11-unix:/tmp/.X11-unix:rw
  )
  if [[ -n "${XAUTHORITY:-}" && -f "${XAUTHORITY}" ]]; then
    X11_DOCKER_ARGS+=(
      --volume "${XAUTHORITY}:${XAUTHORITY}:ro"
      --env "XAUTHORITY=${XAUTHORITY}"
    )
  fi
}

# display::_configure_wsl
#   Uses WSLg's X11/Wayland sockets, which are exposed under /mnt/wslg.
function display::_configure_wsl {
  X11_DOCKER_ARGS=(
    --env "DISPLAY=${DISPLAY:-:0}"
    --volume /tmp/.X11-unix:/tmp/.X11-unix:rw
  )
  if [[ -d /mnt/wslg ]]; then
    X11_DOCKER_ARGS+=(
      --volume /mnt/wslg:/mnt/wslg:rw
      --env "WAYLAND_DISPLAY=${WAYLAND_DISPLAY:-wayland-0}"
      --env "XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/mnt/wslg/runtime-dir}"
    )
  fi
}

# display::configure
#   Detects the host and fills X11_DOCKER_ARGS with the appropriate forwarding
#   arguments. Aborts on platforms without a supported X server path.
function display::configure {
  X11_DOCKER_ARGS=()
  local platform
  platform="$(display::detect_platform)"
  case "${platform}" in
    macos) display::_configure_macos ;;
    linux) display::_configure_linux ;;
    wsl) display::_configure_wsl ;;
    *) common::die "unsupported platform for X11 forwarding: $(uname -s)" ;;
  esac
}
