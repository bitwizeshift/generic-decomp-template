#!/usr/bin/env bash
#
# Single source of truth for image coordinates and pinned tool versions. Sourced
# by the build script and the Ghidra wrapper scripts. Every value may be
# overridden from the environment before sourcing.
#
# The pinned versions must be kept in sync with .docker/dev-container.dockerfile.
[[ -n "${__BFM_CONFIG_SH:-}" ]] && return 0
readonly __BFM_CONFIG_SH=1

readonly GHCR_IMAGE="${GHCR_IMAGE:-ghcr.io/bitwizeshift/generic-decomp-template}"
readonly IMAGE_TAG="${IMAGE_TAG:-latest}"
readonly LOCAL_IMAGE_TAG="${LOCAL_IMAGE_TAG:-local}"

readonly GHIDRA_VERSION="${GHIDRA_VERSION:-12.1.2}"
readonly GHIDRA_RELEASE_DATE="${GHIDRA_RELEASE_DATE:-20260605}"
readonly GHIDRA_SHA256="${GHIDRA_SHA256:-b62e81a0390618466c019c60d8c2f796ced2509c4c1aea4a37644a77272cf99d}"
readonly TEMURIN_VERSION="${TEMURIN_VERSION:-21.0.11+10}"
readonly CMAKE_VERSION="${CMAKE_VERSION:-4.3.3}"
readonly NINJA_VERSION="${NINJA_VERSION:-1.13.1}"
readonly LLVM_VERSION="${LLVM_VERSION:-21}"

# GhidraMCP (bethington/ghidra-mcp): pinned release staged into the image as a
# headless server jar + Python stdio bridge. See .docker/dev-container.dockerfile.
readonly GHIDRAMCP_VERSION="${GHIDRAMCP_VERSION:-5.13.1}"
readonly GHIDRAMCP_ZIP_SHA256="${GHIDRAMCP_ZIP_SHA256:-833df47c2694fdb99337a129335311b441555310eade4319f6d994e558a62a85}"
readonly GHIDRAMCP_BRIDGE_SHA256="${GHIDRAMCP_BRIDGE_SHA256:-0c5a0c7182e964372d2c9cbbfe489bbd42c00efc585ac75b3d4af0b6ef673e02}"
readonly GHIDRAMCP_REQ_SHA256="${GHIDRAMCP_REQ_SHA256:-6c26c66ee830b1f46803b0165543855ccb379b55ef845d425c41ae0a2160bc92}"

# JVM options applied to GUI launches. The XRender Java2D pipeline renders
# incorrectly over XQuartz (black-on-black, wrong colors), so it is disabled by
# default in favor of the plain X11 pipeline. Override or extend as needed.
readonly GHIDRA_GUI_VMARGS="${GHIDRA_GUI_VMARGS:--Dsun.java2d.xrender=false}"

# Repo-relative directory (gitignored) holding single-user Ghidra projects.
# Must not start with '.': Ghidra rejects project-location path elements that do.
readonly GHIDRA_PROJECT_DIRNAME="${GHIDRA_PROJECT_DIRNAME:-ghidra-projects}"
# Mount point for the repository inside the container.
readonly CONTAINER_WORKSPACE="${CONTAINER_WORKSPACE:-/workspace}"
# Run the containers as the host user (non-root) so bind-mounted files keep the
# host's ownership and stay writable. This UID has no /etc/passwd entry in the
# image, so HOME is set explicitly to a gitignored directory inside the mounted
# workspace; Ghidra stores its settings under ${CONTAINER_HOME}/.config/ghidra.
readonly CONTAINER_USER="${CONTAINER_USER:-$(id -u):$(id -g)}"
readonly CONTAINER_HOME="${CONTAINER_HOME:-${CONTAINER_WORKSPACE}/${GHIDRA_PROJECT_DIRNAME}/.home}"

# MCP runtime wiring. The headless server runs as a long-lived, named container
# that binds the REST API to its own loopback; the stdio bridge is then run with
# `docker exec` *inside* that container, so it reaches the server over loopback
# without a shared network or auth token (the server refuses to bind a non-
# loopback address without GHIDRA_MCP_AUTH_TOKEN). In-image paths point at the
# artifacts staged by the Dockerfile.
readonly GHIDRA_MCP_SERVER_CONTAINER="${GHIDRA_MCP_SERVER_CONTAINER:-ghidra-mcp-server}"
readonly GHIDRA_MCP_PORT="${GHIDRA_MCP_PORT:-8089}"
readonly GHIDRA_MCP_BIND_ADDRESS="${GHIDRA_MCP_BIND_ADDRESS:-127.0.0.1}"
readonly GHIDRA_MCP_LAUNCHER="${GHIDRA_MCP_LAUNCHER:-/opt/ghidra-mcp/run-headless-server.sh}"
readonly GHIDRA_MCP_BRIDGE="${GHIDRA_MCP_BRIDGE:-/opt/ghidra-mcp/bridge_mcp_ghidra.py}"
readonly GHIDRA_MCP_PYTHON="${GHIDRA_MCP_PYTHON:-/opt/ghidra-mcp/venv/bin/python}"
# Ghidra's user settings dir is created with restrictive perms that the macOS
# bind mount does not round-trip (the read bit is lost), which breaks startup.
# Keep the server's HOME (settings/logs only — not the project) on a container-
# local path so it lives on a normal filesystem. Ephemeral per container.
readonly GHIDRA_MCP_CONTAINER_HOME="${GHIDRA_MCP_CONTAINER_HOME:-/tmp/ghidra-mcp-home}"
