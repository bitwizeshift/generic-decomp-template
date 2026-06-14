#!/usr/bin/env bash
#
# Runs Ghidra tools inside the project's container image. Composes the common
# `docker run` invocation (repo bind mount, persisted projects + user settings)
# and delegates X11 wiring to display.sh for the GUI tools.
[[ -n "${__BFM_GHIDRA_SH:-}" ]] && return 0
readonly __BFM_GHIDRA_SH=1

# Resolve sibling libraries relative to this file so the module works no matter
# how it was sourced.
__BFM_GHIDRA_LIB_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=scripts/lib/config.sh
source "${__BFM_GHIDRA_LIB_DIR}/config.sh"
# shellcheck source=scripts/lib/common.sh
source "${__BFM_GHIDRA_LIB_DIR}/common.sh"
# shellcheck source=scripts/lib/display.sh
source "${__BFM_GHIDRA_LIB_DIR}/display.sh"

# Populated by ghidra::_compose_base_args; consumed by ghidra::_assemble.
declare -a GHIDRA_DOCKER_ARGS=()
# Populated by ghidra::_assemble; the full container-run argv (sans tool/args).
declare -a GHIDRA_RUN_CMD=()

# ghidra::image_ref
#   Prints the image reference to run. Prefers the locally-built image when it
#   is present (so `build-container.sh` output is used during iteration), and
#   otherwise falls back to the published GHCR image, which `docker run` pulls.
function ghidra::image_ref {
  local engine local_ref ghcr_ref
  engine="$(common::container_engine)"
  local_ref="${GHCR_IMAGE}:${LOCAL_IMAGE_TAG}"
  ghcr_ref="${GHCR_IMAGE}:${IMAGE_TAG}"
  if "${engine}" image inspect "${local_ref}" >/dev/null 2>&1; then
    printf '%s' "${local_ref}"
  else
    printf '%s' "${ghcr_ref}"
  fi
}

# ghidra::_compose_base_args
#   Fills GHIDRA_DOCKER_ARGS with the mounts/env common to every invocation: the
#   repository as the working directory, run as the host user so writes keep the
#   host's ownership. The container HOME lives inside the (bind-mounted) project
#   directory, so Ghidra's user settings persist on the host without a separate
#   mount. A TTY is requested only when the caller is interactive.
function ghidra::_compose_base_args {
  local repo_root project_dir home_dir
  repo_root="$(common::repo_root)"
  project_dir="${repo_root}/${GHIDRA_PROJECT_DIRNAME}"
  home_dir="${project_dir}/.home"
  mkdir -p "${project_dir}" "${home_dir}"

  GHIDRA_DOCKER_ARGS=(
    --rm
    --user "${CONTAINER_USER}"
    --workdir "${CONTAINER_WORKSPACE}"
    --volume "${repo_root}:${CONTAINER_WORKSPACE}:rw"
    --env "HOME=${CONTAINER_HOME}"
    --env "GHIDRA_INSTALL_DIR=/opt/ghidra"
  )
  if [[ -t 0 && -t 1 ]]; then
    GHIDRA_DOCKER_ARGS+=( --interactive --tty )
  fi
}

# ghidra::_assemble
#   Builds GHIDRA_RUN_CMD from the base args, any X11 args, and the image.
function ghidra::_assemble {
  local engine image
  engine="$(common::container_engine)"
  common::require_cmd "${engine}"
  ghidra::_compose_base_args
  image="$(ghidra::image_ref)"

  GHIDRA_RUN_CMD=( "${engine}" run )
  GHIDRA_RUN_CMD+=( "${GHIDRA_DOCKER_ARGS[@]}" )
  if [[ "${#X11_DOCKER_ARGS[@]}" -gt 0 ]]; then
    GHIDRA_RUN_CMD+=( "${X11_DOCKER_ARGS[@]}" )
  fi
  GHIDRA_RUN_CMD+=( "${image}" )
}

# ghidra::exec CONTAINER_PATH [ARGS...]
#   Runs a non-GUI Ghidra tool (by its in-container path) in the container and
#   replaces the current process with it.
function ghidra::exec {
  [[ ${#} -ge 1 ]] || common::die "ghidra::exec requires a container tool path"
  X11_DOCKER_ARGS=()
  ghidra::_assemble
  exec "${GHIDRA_RUN_CMD[@]}" "${@}"
}

# ghidra::exec_gui MODE CLASSNAME [ARGS...]
#   Configures host X11 forwarding and launches a GUI application via
#   support/launch.sh in a foreground MODE (fg | debug | debug-suspend). A
#   foreground mode is required: the default `ghidraRun` backgrounds the JVM and
#   returns, which would let the container exit and kill the GUI.
function ghidra::exec_gui {
  [[ ${#} -ge 2 ]] || common::die "ghidra::exec_gui requires a launch mode and a classname"
  local mode="${1}" classname="${2}"
  shift 2
  display::configure
  ghidra::_assemble
  exec "${GHIDRA_RUN_CMD[@]}" \
    /opt/ghidra/support/launch.sh "${mode}" jdk Ghidra "" "${GHIDRA_GUI_VMARGS}" "${classname}" "${@}"
}
