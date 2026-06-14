# Base Decomp Template

<div align="center"> <!-- markdownlint-disable-line no-inline-html -->

[![Publish Container][ci-badge]][ci-link]
[![Container][ghcr-badge]][ghcr-link]

[![Ghidra][ghidra-badge]][ghidra-link]
[![Temurin][jdk-badge]][jdk-link]
[![LLVM][llvm-badge]][llvm-link]
[![CMake][cmake-badge]][cmake-link]
[![Ninja][ninja-badge]][ninja-link]

</div>

A small template repository/toolkit for creating a generic decompilation project
using a containerized environment to simplify reverse-engineering efforts.

<!-- Status -->
[ci-badge]: https://github.com/bitwizeshift/generic-decomp-template/actions/workflows/publish-container.yml/badge.svg
[ci-link]: https://github.com/bitwizeshift/generic-decomp-template/actions/workflows/publish-container.yml
[ghcr-badge]: https://img.shields.io/badge/ghcr.io-pdx--decomp--template-2496ED?logo=docker&logoColor=white
[ghcr-link]: https://github.com/bitwizeshift/generic-decomp-template/pkgs/container/generic-decomp-template

<!-- Toolchain -->
[ghidra-badge]: https://img.shields.io/badge/Ghidra-12.1.2-CF3A24
[ghidra-link]: https://github.com/NationalSecurityAgency/ghidra
[jdk-badge]: https://img.shields.io/badge/Temurin-21-FF7518?logo=openjdk&logoColor=white
[jdk-link]: https://adoptium.net
[llvm-badge]: https://img.shields.io/badge/LLVM-21-262D3A?logo=llvm&logoColor=white
[llvm-link]: https://llvm.org
[cmake-badge]: https://img.shields.io/badge/CMake-4.3.3-064F8C?logo=cmake&logoColor=white
[cmake-link]: https://cmake.org
[ninja-badge]: https://img.shields.io/badge/Ninja-1.13.1-7A7A7A
[ninja-link]: https://ninja-build.org

## Table of Contents

- [🔧 **Requirements**](#-requirements)
- [🚀 **Quick Start**](#-quick-start)
- [💼 **License**](#️-license)

## 🔧 Requirements

Host tools:

- [Docker](https://docs.docker.com/get-docker/) (with `buildx` for multi-arch
  builds)
- `git`
- `bash`

To display the Ghidra GUI from the container you will need an X11 server on the
host:

- **macOS** — [XQuartz](https://www.xquartz.org/) and `socat` (`brew install --cask xquartz` + `brew install socat`); the GUI scripts bridge XQuartz to the container automatically
- **Linux** — a running X server (and `xhost`)
- **WSL** — WSLg (bundled with current WSL)

See the [guide](doc/guide.md#opening-the-gui) for per-platform X11 setup.

## 🚀 Quick Start

```sh
git clone https://github.com/bitwizeshift/generic-decomp-template.git
cd generic-decomp-template

# Verify prerequisites, build the image if needed, and (macOS) start the GUI
# bridge. Safe to re-run.
scripts/setup.sh

# Launch the Ghidra GUI (forwarded to the host X server).
scripts/ghidra-gui.sh

# Or drive Ghidra from Claude over MCP: start the headless server, then use the
# `ghidra` MCP server (pre-wired in .mcp.json). Run `/mcp` in Claude to confirm.
scripts/ghidra-mcp-server.sh start path/to/binary
```

The Ghidra wrapper scripts use the locally-built image when present, and
otherwise pull `ghcr.io/bitwizeshift/generic-decomp-template:latest`.
Ghidra projects are written to `ghidra-projects/` in the repo root (gitignored).

[GhidraMCP](https://github.com/bethington/ghidra-mcp) is bundled so Claude (or any
MCP client) can analyze programs headlessly; see the
[MCP integration guide](doc/guide.md#mcp-integration-claude).

Full more information about per-script usage, GUI setup, and container
information are documented in the [user guide](doc/guide.md).

## 💼 License

Projects using this template are subject to the [MIT License](LICENSE-MIT)
or the [Apache License 2.0](LICENSE-APACHE), at your option.
