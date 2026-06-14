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
# Extra `docker run` flags appended by callers (e.g. the MCP network/env wiring),
# kept separate from the X11 flags. Reset by each exec entry point.
declare -a GHIDRA_EXTRA_DOCKER_ARGS=()
# Controls stdin/TTY attachment for the run: 'auto' (a TTY only when interactive,
# the default), 'interactive' (stdin only, no TTY — required for the stdio MCP
# bridge, whose JSON-RPC stream a TTY would corrupt), or 'none' (neither, for the
# detached server).
declare GHIDRA_TTY_MODE="auto"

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

  GHIDRA_DOCKER_ARGS=()
  # Auto-remove on exit, unless a caller wants the stopped container to persist
  # (e.g. the detached MCP server, so its logs survive a startup crash).
  if [[ "${GHIDRA_REMOVE_ON_EXIT:-1}" == "1" ]]; then
    GHIDRA_DOCKER_ARGS+=( --rm )
  fi
  GHIDRA_DOCKER_ARGS+=(
    --user "${CONTAINER_USER}"
    --workdir "${CONTAINER_WORKSPACE}"
    --volume "${repo_root}:${CONTAINER_WORKSPACE}:rw"
    --env "HOME=${CONTAINER_HOME}"
    --env "GHIDRA_INSTALL_DIR=/opt/ghidra"
  )
  case "${GHIDRA_TTY_MODE}" in
    interactive) GHIDRA_DOCKER_ARGS+=( --interactive ) ;;
    none) : ;;
    auto | *) [[ -t 0 && -t 1 ]] && GHIDRA_DOCKER_ARGS+=( --interactive --tty ) ;;
  esac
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
  if [[ "${#GHIDRA_EXTRA_DOCKER_ARGS[@]}" -gt 0 ]]; then
    GHIDRA_RUN_CMD+=( "${GHIDRA_EXTRA_DOCKER_ARGS[@]}" )
  fi
  GHIDRA_RUN_CMD+=( "${image}" )
}

# ghidra::exec CONTAINER_PATH [ARGS...]
#   Runs a non-GUI Ghidra tool (by its in-container path) in the container and
#   replaces the current process with it.
function ghidra::exec {
  [[ ${#} -ge 1 ]] || common::die "ghidra::exec requires a container tool path"
  X11_DOCKER_ARGS=()
  GHIDRA_EXTRA_DOCKER_ARGS=()
  GHIDRA_TTY_MODE="auto"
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
  GHIDRA_EXTRA_DOCKER_ARGS=()
  GHIDRA_TTY_MODE="auto"
  display::configure
  ghidra::_assemble
  exec "${GHIDRA_RUN_CMD[@]}" \
    /opt/ghidra/support/launch.sh "${mode}" jdk Ghidra "" "${GHIDRA_GUI_VMARGS}" "${classname}" "${@}"
}

# ghidra::mcp_server_start [CONTAINER_PROGRAM_PATH]
#   Starts the headless GhidraMCP REST server as a detached, named container that
#   binds the REST API to its own loopback. An optional in-container program path
#   (under the workspace mount) is imported on startup; otherwise load a program
#   later via the MCP import_file tool. No-op if the container already exists.
#   Detects an immediate startup crash and surfaces the logs.
function ghidra::mcp_server_start {
  local engine program_file="${1:-}"
  engine="$(common::container_engine)"
  common::require_cmd "${engine}"

  if "${engine}" container inspect "${GHIDRA_MCP_SERVER_CONTAINER}" >/dev/null 2>&1; then
    common::log_info "MCP server '${GHIDRA_MCP_SERVER_CONTAINER}' already exists; use 'restart' to recreate it"
    return 0
  fi

  X11_DOCKER_ARGS=()
  GHIDRA_TTY_MODE="none"
  GHIDRA_REMOVE_ON_EXIT="0"
  GHIDRA_EXTRA_DOCKER_ARGS=(
    --detach
    --name "${GHIDRA_MCP_SERVER_CONTAINER}"
    --env "HOME=${GHIDRA_MCP_CONTAINER_HOME}"
    --env "GHIDRA_MCP_PORT=${GHIDRA_MCP_PORT}"
    --env "GHIDRA_MCP_BIND_ADDRESS=${GHIDRA_MCP_BIND_ADDRESS}"
    --env "PROJECT_PATH=${CONTAINER_WORKSPACE}/${GHIDRA_PROJECT_DIRNAME}"
  )
  if [[ -n "${program_file}" ]]; then
    GHIDRA_EXTRA_DOCKER_ARGS+=( --env "PROGRAM_FILE=${program_file}" )
  fi

  ghidra::_assemble
  common::log_info "Starting MCP server '${GHIDRA_MCP_SERVER_CONTAINER}' (loopback port ${GHIDRA_MCP_PORT})"
  "${GHIDRA_RUN_CMD[@]}" "${GHIDRA_MCP_LAUNCHER}" >/dev/null

  # Catch an immediate crash so the failure (and its logs) is not silent.
  sleep 2
  if [[ -z "$("${engine}" ps --filter "name=^/${GHIDRA_MCP_SERVER_CONTAINER}$" \
    --filter "status=running" --format '{{.Names}}')" ]]; then
    common::log_error "MCP server exited during startup. Recent logs:"
    "${engine}" logs --tail 20 "${GHIDRA_MCP_SERVER_CONTAINER}" >&2 || true
    "${engine}" rm -f "${GHIDRA_MCP_SERVER_CONTAINER}" >/dev/null 2>&1 || true
    common::die "MCP server failed to start"
  fi
  common::log_info "MCP server starting"
}

# ghidra::mcp_server_stop
#   Removes the headless server container (started with --rm, so this also stops
#   it). Quiet no-op when it is not present.
function ghidra::mcp_server_stop {
  local engine
  engine="$(common::container_engine)"
  if "${engine}" container inspect "${GHIDRA_MCP_SERVER_CONTAINER}" >/dev/null 2>&1; then
    "${engine}" rm -f "${GHIDRA_MCP_SERVER_CONTAINER}" >/dev/null
    common::log_info "Stopped MCP server '${GHIDRA_MCP_SERVER_CONTAINER}'"
  else
    common::log_info "MCP server '${GHIDRA_MCP_SERVER_CONTAINER}' is not running"
  fi
}

# ghidra::mcp_server_status
#   Reports whether the headless server container is running and, if so, whether
#   the REST API is answering yet. Exit status: 0 = ready, 1 = not running.
function ghidra::mcp_server_status {
  local engine running
  engine="$(common::container_engine)"
  running="$("${engine}" ps --filter "name=^/${GHIDRA_MCP_SERVER_CONTAINER}$" \
    --filter "status=running" --format '{{.Names}}')"
  if [[ -z "${running}" ]]; then
    common::log_warn "MCP server '${GHIDRA_MCP_SERVER_CONTAINER}' is not running"
    return 1
  fi
  if "${engine}" exec "${GHIDRA_MCP_SERVER_CONTAINER}" \
    curl -fsS -o /dev/null "http://127.0.0.1:${GHIDRA_MCP_PORT}/check_connection" 2>/dev/null; then
    common::log_info "MCP server '${GHIDRA_MCP_SERVER_CONTAINER}' is running and ready (REST on loopback port ${GHIDRA_MCP_PORT})"
  else
    common::log_info "MCP server '${GHIDRA_MCP_SERVER_CONTAINER}' is running but not answering yet (still initializing?)"
  fi
  return 0
}

# ghidra::mcp_server_logs [EXTRA_ARGS...]
#   Streams the headless server container's logs (passes through e.g. -f).
function ghidra::mcp_server_logs {
  local engine
  engine="$(common::container_engine)"
  exec "${engine}" logs "${@}" "${GHIDRA_MCP_SERVER_CONTAINER}"
}

# ghidra::exec_mcp_bridge [ARGS...]
#   Runs the Python MCP stdio bridge *inside* the already-running server
#   container via `docker exec` (attached over stdin, no TTY), so it reaches the
#   loopback-bound REST API without a shared network or auth token. Replaces the
#   current process. Invoked by Claude via .mcp.json, not by hand. Requires the
#   server to be running (scripts/ghidra-mcp-server.sh start).
function ghidra::exec_mcp_bridge {
  local engine
  engine="$(common::container_engine)"
  common::require_cmd "${engine}"
  exec "${engine}" exec --interactive \
    --env "GHIDRA_MCP_URL=http://127.0.0.1:${GHIDRA_MCP_PORT}" \
    "${GHIDRA_MCP_SERVER_CONTAINER}" \
    "${GHIDRA_MCP_PYTHON}" "${GHIDRA_MCP_BRIDGE}" --transport stdio "${@}"
}

# ghidra::to_container_path HOST_OR_CONTAINER_PATH
#   Maps a host path that lives under the repo root to its in-container location
#   (under the workspace mount). Paths that are not under the repo (or do not
#   exist on the host) are passed through unchanged, so already-container paths
#   work too.
function ghidra::to_container_path {
  local path="${1}" repo_root abs
  repo_root="$(common::repo_root)"
  if [[ -e "${path}" ]]; then
    abs="$(cd "$(dirname "${path}")" && pwd)/$(basename "${path}")"
    if [[ "${abs}" == "${repo_root}/"* ]]; then
      printf '%s/%s' "${CONTAINER_WORKSPACE}" "${abs#"${repo_root}/"}"
      return 0
    fi
  fi
  printf '%s' "${path}"
}
