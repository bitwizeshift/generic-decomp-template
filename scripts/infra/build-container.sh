#!/usr/bin/env bash
#
# Builds the development container image locally from the pinned build args in
# scripts/lib/config.sh. Any extra arguments are forwarded to the build command
# (e.g. --no-cache, --platform linux/arm64).
#
# Usage: scripts/build-container.sh [extra docker build args...]
set -euo pipefail
IFS=$'\n\t'

REPO_ROOT="$(git rev-parse --show-toplevel)"
readonly REPO_ROOT
# shellcheck source=scripts/lib/config.sh
source "${REPO_ROOT}/scripts/lib/config.sh"
# shellcheck source=scripts/lib/common.sh
source "${REPO_ROOT}/scripts/lib/common.sh"

# main ARGS...
#   Runs the container build, tagging both the local and published references.
function main {
  local engine
  engine="$(common::container_engine)"
  common::require_cmd "${engine}"

  common::log_info "Building ${GHCR_IMAGE}:${LOCAL_IMAGE_TAG} (also tagged :${IMAGE_TAG})"
  "${engine}" build \
    --file "${REPO_ROOT}/.docker/dev-container.dockerfile" \
    --tag "${GHCR_IMAGE}:${LOCAL_IMAGE_TAG}" \
    --tag "${GHCR_IMAGE}:${IMAGE_TAG}" \
    --build-arg "GHIDRA_VERSION=${GHIDRA_VERSION}" \
    --build-arg "GHIDRA_RELEASE_DATE=${GHIDRA_RELEASE_DATE}" \
    --build-arg "GHIDRA_SHA256=${GHIDRA_SHA256}" \
    --build-arg "TEMURIN_VERSION=${TEMURIN_VERSION}" \
    --build-arg "CMAKE_VERSION=${CMAKE_VERSION}" \
    --build-arg "NINJA_VERSION=${NINJA_VERSION}" \
    --build-arg "LLVM_VERSION=${LLVM_VERSION}" \
    --build-arg "GHIDRAMCP_VERSION=${GHIDRAMCP_VERSION}" \
    --build-arg "GHIDRAMCP_ZIP_SHA256=${GHIDRAMCP_ZIP_SHA256}" \
    --build-arg "GHIDRAMCP_BRIDGE_SHA256=${GHIDRAMCP_BRIDGE_SHA256}" \
    --build-arg "GHIDRAMCP_REQ_SHA256=${GHIDRAMCP_REQ_SHA256}" \
    "${@}" \
    "${REPO_ROOT}"
}

main "${@}"
