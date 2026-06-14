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
