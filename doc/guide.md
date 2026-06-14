# Usage Guide

How to build the image and run each script. All scripts resolve the repository
root with `git rev-parse`, so they work from any directory inside the repo.

## Contents

- [Setup](#setup)
- [Image management](#image-management)
- [Where things live](#where-things-live)
- [Opening the GUI](#opening-the-gui)
- [GUI scripts](#gui-scripts)
- [Headless and CLI scripts](#headless-and-cli-scripts)
- [Configuration](#configuration)

## Setup

### `setup.sh`

Prepares the environment in one step: verifies the host prerequisites, builds
the image if neither a local nor pulled image exists, and on macOS starts the
[XQuartz bridge](#macos-xquartz-bridgesh). Safe to re-run.

```sh
scripts/setup.sh
```

## Image management

### `build-container.sh`

Builds the image from the pinned versions in `scripts/lib/config.sh`, tagging it
`:local` and `:latest`. Extra arguments are forwarded to the build command.

```sh
scripts/infra/build-container.sh
scripts/infra/build-container.sh --no-cache
scripts/infra/build-container.sh --platform linux/amd64
```

## Where things live

The Ghidra scripts mount the repository at `/workspace` (the working directory),
so reference paths inside Ghidra relative to it. The containers run as your host
user (non-root), so everything written stays owned by you. Two directories under
the repo persist state across runs, both gitignored:

- `ghidra-projects/` holds the Ghidra projects (`.gpr` / `.rep`).
- `ghidra-projects/.home/` is the container's `HOME`, where Ghidra keeps its
  user settings (`.config/ghidra`).

The project directory name must not begin with `.` — Ghidra rejects such
project locations.

## Opening the GUI

The GUI scripts forward the container's display to an X11 server on the host.
The scripts set `DISPLAY` and authorize the local connection automatically; the
X11 server itself is a one-time host setup.

### macOS (XQuartz)

XQuartz only exposes a unix-domain socket, which containers cannot reach. The
GUI scripts bridge it to TCP with `socat` automatically (see
[`macos-xquartz-bridge.sh`](#macos-xquartz-bridgesh)). One-time host setup:

```sh
brew install --cask xquartz socat
open -a XQuartz
```

You do **not** need XQuartz's *Allow connections from network clients* option:
the bridge connects to XQuartz locally, and the scripts authorize local clients
with `xhost +local:`. The bridge binds to `127.0.0.1` only, so the X server is
not exposed to the network. `xhost +local:` grants local (same-machine) clients
access to XQuartz for the session; revoke it with `xhost -local:`.

**Rendering:** Java's XRender pipeline renders incorrectly over XQuartz (black
backgrounds, wrong colors). The GUI scripts disable it by default via
`GHIDRA_GUI_VMARGS=-Dsun.java2d.xrender=false` (see
[Configuration](#configuration)). If artifacts persist, also disable XQuartz's
RENDER extension and restart it:

```sh
defaults write org.xquartz.X11 enable_render_extension 0
osascript -e 'quit app "XQuartz"'; open -a XQuartz
```

### Linux

Ensure an X server is running. The scripts forward `$DISPLAY`, bind-mount
`/tmp/.X11-unix`, pass `$XAUTHORITY` when set, and run `xhost +local:`.

### WSL

WSLg supplies the X11/Wayland sockets under `/mnt/wslg`; the scripts mount them
and forward `$DISPLAY`. No extra setup is required on current WSL.

## GUI scripts

### `ghidra-gui.sh`

Launches the Ghidra GUI (`ghidraRun`). Arguments pass through.

```sh
scripts/ghidra-gui.sh
scripts/ghidra-gui.sh /workspace/ghidra-projects/example-project.gpr
```

### `ghidra-debug.sh`

Launches the Ghidra GUI in debug mode (a foreground launch that also opens the
JDWP debug port).

```sh
scripts/ghidra-debug.sh
```

### `macos-xquartz-bridge.sh`

macOS only. Manages the `socat` bridge from XQuartz's unix socket to TCP. The
GUI scripts call `start` automatically; use it directly to inspect or tear down
the bridge.

```sh
scripts/macos-xquartz-bridge.sh start    # default; idempotent
scripts/macos-xquartz-bridge.sh status
scripts/macos-xquartz-bridge.sh stop
```

It binds to `127.0.0.1:6000` and runs `xhost +local:`. Override the bind address
or port with `XQUARTZ_BRIDGE_BIND` / `XQUARTZ_BRIDGE_PORT` (e.g. for Docker
Desktop, where the container may not reach the host via loopback).

## Headless and CLI scripts

These run non-interactively in the container and do not require X11.

### `ghidra-headless.sh`

Wraps `analyzeHeadless`. The first two arguments are the project location and
project name; the rest are headless options.

```sh
# Create/open project 'example-project' under ghidra-projects/ and import a binary.
scripts/ghidra-headless.sh ghidra-projects example-project \
  -import /workspace/path/to/binary -overwrite

# Run a script against an existing program.
scripts/ghidra-headless.sh ghidra-projects example-project \
  -process -scriptPath /workspace/scripts/ghidra -postScript MyScript.java
```

### `ghidra-pyghidra.sh`

Wraps `pyghidraRun` — Ghidra under a native CPython interpreter.

```sh
scripts/ghidra-pyghidra.sh /workspace/path/to/script.py
```

### `ghidra-jshell.sh`

Wraps `jshellRun` — a Java REPL preloaded with the Ghidra classpath.

```sh
scripts/ghidra-jshell.sh
```

### `ghidra-build-jar.sh`

Wraps `buildGhidraJar` to produce a standalone Ghidra JAR.

```sh
scripts/ghidra-build-jar.sh
```

### `ghidra-sleigh.sh`

Wraps the `sleigh` processor-specification compiler.

```sh
scripts/ghidra-sleigh.sh /workspace/path/to/spec.slaspec
```

### `ghidra-clean.sh`

Wraps `ghidraClean` to remove temporary project artifacts.

```sh
scripts/ghidra-clean.sh /workspace/ghidra-projects/example-project.rep
```

### `ghidra-support.sh`

Runs any other tool under Ghidra's `support/` directory (e.g. `convertStorage`,
`bsim`, `launch.sh`).

```sh
scripts/ghidra-support.sh convertStorage --help
```

## Configuration

There are several variables that can be overridden from the environment to
configure the scripts' behavior. They are defined below:

- `IMAGE_TAG` - Configures the container image tag to pull when running the
  container images. By default, this will be set to `latest`. This enables
  running custom or locally built images without modifying the scripts.

- `CONTAINER_USER` - Configures the user the containers run as. By default, this
  is the host user's `UID:GID`, so the containers run non-root and bind-mounted
  files keep your ownership.

- `GHIDRA_PROJECT_DIRNAME` - Configures the name of the directory in the
  repository where Ghidra projects will be stored. By default, this is
  `ghidra-projects`.

- `GHIDRA_GUI_VMARGS` - Configures the JVM options applied to GUI launches. By
  default, this disables Java's XRender pipeline, which renders incorrectly
  over XQuartz on macOS.

- `XQUARTZ_BRIDGE_BIND` - Configures the bind address for the macOS XQuartz TCP
  bridge.

- `XQUARTZ_BRIDGE_PORT` - Configures the TCP port for the macOS XQuartz bridge.

Example:

```bash
GHIDRA_GUI_VMARGS="-Dsun.java2d.xrender=false -Xmx4G" scripts/ghidra-gui.sh
```
