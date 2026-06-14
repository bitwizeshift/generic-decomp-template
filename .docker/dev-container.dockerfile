FROM mcr.microsoft.com/devcontainers/base:ubuntu-24.04

# Use bash with pipefail so the `... | sha256sum -c -` integrity checks fail the
# build when a download is corrupted, and so bash parameter expansion is available.
SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Base build dependencies plus the X11/AWT runtime libraries and fonts required
# by Ghidra's Swing GUI when forwarded over X11.
RUN apt-get update &&                                                          \
    apt-get install -y --no-install-recommends                                 \
      build-essential                                                          \
      ca-certificates                                                          \
      curl                                                                     \
      git                                                                      \
      gnupg                                                                    \
      lsb-release                                                              \
      software-properties-common                                               \
      unzip                                                                    \
      wget                                                                     \
      python3                                                                  \
      python3-pip                                                              \
      python3-venv                                                             \
      fontconfig                                                               \
      fonts-dejavu                                                             \
      libfreetype6                                                             \
      libxext6                                                                 \
      libxi6                                                                   \
      libxrandr2                                                               \
      libxrender1                                                              \
      libxt6                                                                   \
      libxtst6                                                                 \
      &&                                                                       \
    rm -rf /var/lib/apt/lists/*

# Eclipse Temurin JDK 21 (Ghidra requires JDK 21). The release tag uses '+' and
# the asset filename uses '_'; both are derived from TEMURIN_VERSION at build time.
ARG TEMURIN_FEATURE=21
ARG TEMURIN_VERSION=21.0.11+10
ARG TEMURIN_SHA256_AMD64=4b2220e232a97997b436ca6ab15cbf70171ecff52958a46159dfa5a8c44ca4de
ARG TEMURIN_SHA256_ARM64=8d498ec88e1c1989fab95c6784240ab92d011e29c54d20a3f9c324b13476f9ad
RUN arch="$(uname -m)" &&                                                      \
    case "${arch}" in                                                          \
      x86_64)  jdk_arch=x64;     sha="${TEMURIN_SHA256_AMD64}";;               \
      aarch64) jdk_arch=aarch64; sha="${TEMURIN_SHA256_ARM64}";;               \
      *) echo "unsupported architecture: ${arch}" >&2; exit 1;;                \
    esac &&                                                                    \
    file_version="${TEMURIN_VERSION/+/_}" &&                                   \
    tag="jdk-${TEMURIN_VERSION/+/%2B}" &&                                      \
    file="OpenJDK${TEMURIN_FEATURE}U-jdk_${jdk_arch}_linux_hotspot_${file_version}.tar.gz" && \
    url="https://github.com/adoptium/temurin${TEMURIN_FEATURE}-binaries/releases/download/${tag}/${file}" && \
    curl -fsSL -o /tmp/jdk.tar.gz "${url}" &&                                  \
    echo "${sha}  /tmp/jdk.tar.gz" | sha256sum -c - &&                         \
    mkdir -p /opt/local/jdk &&                                                 \
    tar -xzf /tmp/jdk.tar.gz -C /opt/local/jdk --strip-components=1 &&         \
    rm -f /tmp/jdk.tar.gz
ENV JAVA_HOME="/opt/local/jdk"
ENV PATH="/opt/local/jdk/bin:${PATH}"

# CMake (installed from the Kitware release script, not apt).
ARG CMAKE_VERSION=4.3.3
ARG CMAKE_SHA256_AMD64=c4aff42ccac97da02e0bf1b2b4dcfd618da65955af9ee0faea65a1c08a9fd679
ARG CMAKE_SHA256_ARM64=09b4d399bab64b389107e7f976b69ed8c62772f805da7bd60559a934884eef0e
RUN arch="$(uname -m)" &&                                                      \
    case "${arch}" in                                                          \
      x86_64)  sha="${CMAKE_SHA256_AMD64}";;                                   \
      aarch64) sha="${CMAKE_SHA256_ARM64}";;                                   \
      *) echo "unsupported architecture: ${arch}" >&2; exit 1;;                \
    esac &&                                                                    \
    url="https://github.com/Kitware/CMake/releases/download/v${CMAKE_VERSION}/cmake-${CMAKE_VERSION}-linux-${arch}.sh" && \
    curl -fsSL -o /tmp/cmake.sh "${url}" &&                                    \
    echo "${sha}  /tmp/cmake.sh" | sha256sum -c - &&                           \
    mkdir -p /opt/local/cmake &&                                               \
    bash /tmp/cmake.sh --skip-license --prefix=/opt/local/cmake &&             \
    rm -f /tmp/cmake.sh
ENV PATH="/opt/local/cmake/bin:${PATH}"

# Ninja (installed from the GitHub release archive, not apt).
ARG NINJA_VERSION=1.13.1
ARG NINJA_SHA256_AMD64=0830252db77884957a1a4b87b05a1e2d9b5f658b8367f82999a941884cbe0238
ARG NINJA_SHA256_ARM64=740f1b9f9d8ae68438240a6a2f3f7a27fc8b1946d2024a6a6b25857ee877987b
RUN arch="$(uname -m)" &&                                                      \
    case "${arch}" in                                                          \
      x86_64)  asset=ninja-linux;         sha="${NINJA_SHA256_AMD64}";;        \
      aarch64) asset=ninja-linux-aarch64; sha="${NINJA_SHA256_ARM64}";;        \
      *) echo "unsupported architecture: ${arch}" >&2; exit 1;;                \
    esac &&                                                                    \
    url="https://github.com/ninja-build/ninja/releases/download/v${NINJA_VERSION}/${asset}.zip" && \
    curl -fsSL -o /tmp/ninja.zip "${url}" &&                                   \
    echo "${sha}  /tmp/ninja.zip" | sha256sum -c - &&                          \
    mkdir -p /opt/local/ninja/bin &&                                           \
    unzip -q /tmp/ninja.zip -d /opt/local/ninja/bin &&                         \
    chmod +x /opt/local/ninja/bin/ninja &&                                     \
    rm -f /tmp/ninja.zip
ENV PATH="/opt/local/ninja/bin:${PATH}"

# LLVM/Clang toolchain via the official apt.llvm.org channel, then expose the
# tools under an unversioned prefix (matching the Alloy dev-container pattern).
ARG LLVM_VERSION=21
RUN curl -fsSL -o /tmp/llvm.sh https://apt.llvm.org/llvm.sh &&                 \
    chmod +x /tmp/llvm.sh &&                                                   \
    /tmp/llvm.sh "${LLVM_VERSION}" all &&                                      \
    apt-get install -y --no-install-recommends                                 \
      "clang-format-${LLVM_VERSION}"                                           \
      "clang-tidy-${LLVM_VERSION}"                                             \
      "clang-tools-${LLVM_VERSION}"                                            \
      &&                                                                       \
    rm -f /tmp/llvm.sh &&                                                      \
    rm -rf /var/lib/apt/lists/* &&                                             \
    llvm_dir="/opt/local/llvm-${LLVM_VERSION}/bin" &&                          \
    mkdir -p "${llvm_dir}" &&                                                  \
    for tool in clang clang++ clangd clang-tidy clang-format lldb lld; do      \
      ln -sf "/usr/bin/${tool}-${LLVM_VERSION}" "${llvm_dir}/${tool}";         \
    done &&                                                                    \
    for versioned in $(find /usr/bin -name "llvm-*-${LLVM_VERSION}"); do       \
      base="$(basename "${versioned}")" &&                                     \
      ln -sf "${versioned}" "${llvm_dir}/${base%-${LLVM_VERSION}}";            \
    done
ENV PATH="/opt/local/llvm-${LLVM_VERSION}/bin:${PATH}"
ENV CC="/opt/local/llvm-${LLVM_VERSION}/bin/clang"
ENV CXX="/opt/local/llvm-${LLVM_VERSION}/bin/clang++"

# Ghidra. The release asset carries a build-date suffix that cannot be derived
# from the version, so it is pinned via a second ARG; GHIDRA_SHA256 verifies the
# download. Setting GHIDRA_SHA256="" disables verification (e.g. local testing).
ARG GHIDRA_VERSION=12.1.2
ARG GHIDRA_RELEASE_DATE=20260605
ARG GHIDRA_SHA256=b62e81a0390618466c019c60d8c2f796ced2509c4c1aea4a37644a77272cf99d
RUN url="https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_${GHIDRA_VERSION}_build/ghidra_${GHIDRA_VERSION}_PUBLIC_${GHIDRA_RELEASE_DATE}.zip" &&                       \
    curl -fsSL -o /tmp/ghidra.zip "${url}" &&                                  \
    if [ -n "${GHIDRA_SHA256}" ]; then                                         \
      echo "${GHIDRA_SHA256}  /tmp/ghidra.zip" | sha256sum -c -;               \
    fi &&                                                                      \
    unzip -q /tmp/ghidra.zip -d /opt &&                                        \
    mv "/opt/ghidra_${GHIDRA_VERSION}_PUBLIC" /opt/ghidra &&                   \
    rm -f /tmp/ghidra.zip
ENV GHIDRA_INSTALL_DIR="/opt/ghidra"
ENV PATH="/opt/ghidra:/opt/ghidra/support:${PATH}"

# Build Ghidra's native components (decompiler, sleigh, demanglers, ...). The
# release ships prebuilt binaries only for some platforms (e.g. not linux arm64),
# so build them for this image's architecture
RUN cd /opt/ghidra/support/gradle &&                                           \
    ./gradlew --no-daemon buildNatives &&                                      \
    rm -rf /root/.gradle

# GhidraMCP (https://github.com/bethington/ghidra-mcp) — exposes Ghidra to MCP
# clients (e.g. Claude). It is run headless: `GhidraMCPHeadlessServer` is a plain
# `java -cp` process (Ghidra used as a library, no GUI/X11), and a Python stdio
# bridge translates MCP <-> the server's REST API.
ARG GHIDRAMCP_VERSION=5.13.1
ARG GHIDRAMCP_ZIP_SHA256=833df47c2694fdb99337a129335311b441555310eade4319f6d994e558a62a85
ARG GHIDRAMCP_BRIDGE_SHA256=0c5a0c7182e964372d2c9cbbfe489bbd42c00efc585ac75b3d4af0b6ef673e02
ARG GHIDRAMCP_REQ_SHA256=6c26c66ee830b1f46803b0165543855ccb379b55ef845d425c41ae0a2160bc92
RUN base="https://github.com/bethington/ghidra-mcp/releases/download/v${GHIDRAMCP_VERSION}" && \
    mkdir -p /opt/ghidra-mcp &&                                                \
    curl -fsSL -o /tmp/ghidra-mcp.zip "${base}/GhidraMCP-${GHIDRAMCP_VERSION}.zip" && \
    echo "${GHIDRAMCP_ZIP_SHA256}  /tmp/ghidra-mcp.zip" | sha256sum -c - &&    \
    curl -fsSL -o /opt/ghidra-mcp/bridge_mcp_ghidra.py "${base}/bridge_mcp_ghidra.py" && \
    echo "${GHIDRAMCP_BRIDGE_SHA256}  /opt/ghidra-mcp/bridge_mcp_ghidra.py" | sha256sum -c - && \
    curl -fsSL -o /opt/ghidra-mcp/requirements.txt "${base}/requirements.txt" && \
    echo "${GHIDRAMCP_REQ_SHA256}  /opt/ghidra-mcp/requirements.txt" | sha256sum -c - && \
    unzip -q /tmp/ghidra-mcp.zip -d /tmp/ghidra-mcp &&                         \
    cp "$(find /tmp/ghidra-mcp -name 'GhidraMCP-*.jar' | head -1)" /opt/ghidra-mcp/GhidraMCP.jar && \
    jar tf /opt/ghidra-mcp/GhidraMCP.jar > /tmp/ghidra-mcp-jar.list &&         \
    grep 'com/xebyte/headless/GhidraMCPHeadlessServer' /tmp/ghidra-mcp-jar.list >/dev/null && \
    rm -f /tmp/ghidra-mcp-jar.list &&                                          \
    python3 -m venv /opt/ghidra-mcp/venv &&                                    \
    /opt/ghidra-mcp/venv/bin/pip install --no-cache-dir                        \
      -r /opt/ghidra-mcp/requirements.txt &&                                   \
    chmod -R a+rX /opt/ghidra-mcp &&                                           \
    rm -rf /tmp/ghidra-mcp /tmp/ghidra-mcp.zip
ENV GHIDRA_MCP_HOME="/opt/ghidra-mcp"
COPY .docker/ghidra-mcp-headless.sh /opt/ghidra-mcp/run-headless-server.sh
RUN chmod +x /opt/ghidra-mcp/run-headless-server.sh

COPY .docker/entrypoint.sh /opt/local/runtime/entrypoint.sh
RUN chmod +x /opt/local/runtime/entrypoint.sh

ENTRYPOINT [ "/opt/local/runtime/entrypoint.sh" ]
CMD [ "bash" ]
