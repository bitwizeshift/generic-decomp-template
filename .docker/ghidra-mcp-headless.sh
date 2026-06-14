#!/usr/bin/env bash
#
# Launches the bethington/ghidra-mcp headless REST server inside the container.
# Modeled on the project's own docker/entrypoint.sh: it runs the server as a
# plain `java -cp` process (Ghidra is used as a library, no GUI/X11), building
# the classpath from the bundled plugin jar plus the installed Ghidra module jars.
#
# Configured via environment:
#   GHIDRA_MCP_HOME          dir holding GhidraMCP.jar / bridge (default /opt/ghidra-mcp)
#   GHIDRA_INSTALL_DIR       Ghidra install dir (default /opt/ghidra)
#   GHIDRA_MCP_PORT          HTTP port to serve on (default 8089)
#   GHIDRA_MCP_BIND_ADDRESS  bind address (default 127.0.0.1; binding a non-loopback
#                            address requires GHIDRA_MCP_AUTH_TOKEN)
#   JAVA_OPTS                extra JVM options (default -Xmx4g -XX:+UseG1GC)
#   PROGRAM_FILE             optional binary to import/open on startup (--file)
#   PROJECT_PATH             optional Ghidra project directory (--project)
# Any extra arguments are forwarded verbatim to the server.
set -euo pipefail

GHIDRA_MCP_HOME="${GHIDRA_MCP_HOME:-/opt/ghidra-mcp}"
GHIDRA_INSTALL_DIR="${GHIDRA_INSTALL_DIR:-/opt/ghidra}"
GHIDRA_MCP_PORT="${GHIDRA_MCP_PORT:-8089}"
GHIDRA_MCP_BIND_ADDRESS="${GHIDRA_MCP_BIND_ADDRESS:-127.0.0.1}"

# Ghidra writes its user settings/logs under $HOME; make sure it exists and is
# writable. Callers point HOME at a container-local path (see config.sh) because
# the settings dir's restrictive perms do not survive the macOS bind mount.
mkdir -p "${HOME:?HOME must be set}"

# Build the classpath: the plugin jar first, then every Ghidra module jar. The
# globs expand to the literal pattern when nothing matches, so each candidate is
# existence-checked before being appended.
classpath="${GHIDRA_MCP_HOME}/GhidraMCP.jar"
for module_dir in Framework Features Processors; do
  for jar in "${GHIDRA_INSTALL_DIR}"/Ghidra/"${module_dir}"/*/lib/*.jar; do
    [[ -e "${jar}" ]] && classpath="${classpath}:${jar}"
  done
done
# Optional third-party jars shipped alongside the plugin (none in the current
# release, but upstream's entrypoint supports them).
if compgen -G "${GHIDRA_MCP_HOME}/lib/*.jar" >/dev/null 2>&1; then
  for jar in "${GHIDRA_MCP_HOME}"/lib/*.jar; do
    classpath="${classpath}:${jar}"
  done
fi

args=( --port "${GHIDRA_MCP_PORT}" --bind "${GHIDRA_MCP_BIND_ADDRESS}" )
if [[ -n "${PROGRAM_FILE:-}" && -e "${PROGRAM_FILE}" ]]; then
  args+=( --file "${PROGRAM_FILE}" )
fi
if [[ -n "${PROJECT_PATH:-}" && -d "${PROJECT_PATH}" ]]; then
  args+=( --project "${PROJECT_PATH}" )
fi

# JAVA_OPTS is intentionally word-split into individual JVM flags.
# shellcheck disable=SC2086
exec java ${JAVA_OPTS:--Xmx4g -XX:+UseG1GC} \
  -Dghidra.home="${GHIDRA_INSTALL_DIR}" \
  -Dapplication.name=GhidraMCP \
  -classpath "${classpath}" \
  com.xebyte.headless.GhidraMCPHeadlessServer \
  "${args[@]}" "${@}"
