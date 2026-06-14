#!/usr/bin/env bash
#
# Container entrypoint for the standalone `docker run` path. The dev-container
# overrides this, so it only needs to guarantee the toolchain environment is
# present and then hand control to the requested command (defaulting to a shell).
set -euo pipefail

export JAVA_HOME="${JAVA_HOME:-/opt/local/jdk}"
export GHIDRA_INSTALL_DIR="${GHIDRA_INSTALL_DIR:-/opt/ghidra}"

exec "${@:-bash}"
