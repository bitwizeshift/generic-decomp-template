#!/usr/bin/env bash
#
# One-command environment setup. Verifies the host prerequisites, builds the
# container image if it is not already available, and (on macOS) starts the
# XQuartz -> TCP bridge needed for the Ghidra GUI.
#
# Usage: scripts/setup.sh
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/config.sh
source "${REPO_ROOT}/scripts/lib/config.sh"
# shellcheck source=scripts/lib/common.sh
source "${REPO_ROOT}/scripts/lib/common.sh"
# shellcheck source=scripts/lib/display.sh
source "${REPO_ROOT}/scripts/lib/display.sh"

# setup::check_core_tools
#   Verifies the host tools required on every platform.
function setup::check_core_tools {
  common::require_cmd git
  common::require_cmd "$(common::container_engine)"
}

# setup::check_macos_tools
#   Verifies the macOS-only GUI prerequisites and that XQuartz is running.
function setup::check_macos_tools {
  command -v socat >/dev/null 2>&1 ||
    common::die "socat is required for the GUI bridge; install it with: brew install socat"
  command -v xhost >/dev/null 2>&1 ||
    common::die "xhost not found; install XQuartz with: brew install --cask xquartz"
  if ! pgrep -i quartz >/dev/null 2>&1; then
    common::die "XQuartz is not running; start it with: open -a XQuartz"
  fi
}

# setup::ensure_image
#   Builds the image locally when neither the local nor a pulled image exists.
function setup::ensure_image {
  local engine
  engine="$(common::container_engine)"
  if "${engine}" image inspect "${GHCR_IMAGE}:${LOCAL_IMAGE_TAG}" >/dev/null 2>&1 ||
    "${engine}" image inspect "${GHCR_IMAGE}:${IMAGE_TAG}" >/dev/null 2>&1; then
    common::log_info "Container image already present"
    return 0
  fi
  common::log_info "Container image not found; building it"
  "${REPO_ROOT}/scripts/build-container.sh"
}

# main
#   Runs the full setup for the detected platform.
function main {
  local platform
  platform="$(display::detect_platform)"

  setup::check_core_tools
  setup::ensure_image

  if [[ "${platform}" == "macos" ]]; then
    setup::check_macos_tools
    xquartz::ensure_bridge
    common::log_info "GUI bridge ready (DISPLAY=host.docker.internal:$(xquartz::display_number))"
  fi

  common::log_info "Setup complete. Launch the GUI with: scripts/ghidra-gui.sh"
}

main "${@}"
