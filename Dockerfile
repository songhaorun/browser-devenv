FROM lscr.io/linuxserver/webtop:ubuntu-mate

USER root
ENV DEBIAN_FRONTEND=noninteractive

# ─────────────────────────────────────────────────────────────
# 可配置版本号（在 .env 中修改对应变量，设为 latest 自动获取最新版）
# ─────────────────────────────────────────────────────────────
ARG JAVA_VER=17
ARG LLVM_VER=22
ARG ARM_VER=15.2.rel1
ARG CMAKE_VER=4.2.3
ARG CS_VER=latest
ARG CONDA_VER=latest

# ─────────────────────────────────────────────────────────────
# 基础工具 + C/C++ 工具链 + Java + CubeMX 依赖
# ─────────────────────────────────────────────────────────────
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    apt-get update && \
    # 如果 JAVA_VER=latest 则自动获取 apt 中当前最高可用版本
    RESOLVED_JAVA=$(if [ "${JAVA_VER}" = "latest" ]; then \
        apt-cache search 'openjdk-[0-9]*-jdk$' | grep -oP 'openjdk-\K[0-9]+' | sort -n | tail -1; \
    else echo "${JAVA_VER}"; fi) && \
    apt-get install -y --no-install-recommends \
        curl \
        wget \
        git \
        vim \
        tree \
        ca-certificates \
        gnupg \
        lsb-release \
        xz-utils \
        unzip \
        build-essential \
        ninja-build \
        gdb \
        pkg-config \
        openjdk-${RESOLVED_JAVA}-jdk \
        zenity && \
    # 动态写入 JAVA_HOME（支持任意架构和版本）
    JAVA_HOME_PATH=$(update-java-alternatives -l 2>/dev/null | awk '{print $3}' | head -1) && \
    { [ -z "$JAVA_HOME_PATH" ] && JAVA_HOME_PATH=$(dirname $(dirname $(readlink -f $(which java)))); true; } && \
    printf 'export JAVA_HOME="%s"\nexport PATH="$JAVA_HOME/bin:$PATH"\n' "$JAVA_HOME_PATH" \
        > /etc/profile.d/java.sh && \
    echo "JAVA_HOME=${JAVA_HOME_PATH}" >> /etc/environment

# ─────────────────────────────────────────────────────────────
# Docker CLI（DooD：复用宿主机守护进程，仅需客户端）
# ─────────────────────────────────────────────────────────────
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    install -m 0755 -d /etc/apt/keyrings && \
    curl -fsSL https://download.docker.com/linux/ubuntu/gpg \
        | gpg --dearmor -o /etc/apt/keyrings/docker.gpg && \
    echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] \
https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" \
        > /etc/apt/sources.list.d/docker.list && \
    apt-get update && apt-get install -y --no-install-recommends \
        docker-ce-cli \
        docker-compose-plugin
    # docker 组成员关系由 ci/01-fix-docker-group.sh 在容器启动时动态匹配宿主机 socket GID

# ─────────────────────────────────────────────────────────────
# clang + clangd + clang-format
# ─────────────────────────────────────────────────────────────
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    curl -fsSL https://apt.llvm.org/llvm-snapshot.gpg.key \
        | gpg --dearmor -o /usr/share/keyrings/llvm-archive-keyring.gpg && \
    CODENAME=$(lsb_release -cs) && \
    # 如果 LLVM_VER=latest 则自动获取 apt.llvm.org 上当前最高稳定版本号
    RESOLVED_LLVM=$(if [ "${LLVM_VER}" = "latest" ]; then \
        curl -fsSL "https://apt.llvm.org/${CODENAME}/dists/" | grep -oP "llvm-toolchain-${CODENAME}-\K[0-9]+" | sort -n | tail -1; \
    else echo "${LLVM_VER}"; fi) && \
    RESOLVED_LLVM="${RESOLVED_LLVM:-22}" && \
    echo "deb [signed-by=/usr/share/keyrings/llvm-archive-keyring.gpg] \
http://apt.llvm.org/${CODENAME}/ llvm-toolchain-${CODENAME}-${RESOLVED_LLVM} main" \
        > /etc/apt/sources.list.d/llvm.list && \
    apt-get update && apt-get install -y --no-install-recommends \
        clangd-${RESOLVED_LLVM} \
        clang-${RESOLVED_LLVM} \
        clang-format-${RESOLVED_LLVM} && \
    update-alternatives --install /usr/bin/clangd       clangd       /usr/bin/clangd-${RESOLVED_LLVM}       100 && \
    update-alternatives --install /usr/bin/clang        clang        /usr/bin/clang-${RESOLVED_LLVM}        100 && \
    update-alternatives --install /usr/bin/clang-format clang-format /usr/bin/clang-format-${RESOLVED_LLVM} 100

# ─────────────────────────────────────────────────────────────
# Node.js LTS
# ─────────────────────────────────────────────────────────────
RUN --mount=type=cache,target=/var/cache/apt,sharing=locked \
    --mount=type=cache,target=/var/lib/apt,sharing=locked \
    curl -fsSL https://deb.nodesource.com/setup_lts.x | bash - && \
    apt-get install -y --no-install-recommends nodejs && \
    npm install -g npm@latest

# ─────────────────────────────────────────────────────────────
# Arm GNU Toolchain
# ─────────────────────────────────────────────────────────────
RUN --mount=type=bind,source=installers,target=/opt/local-installers,rw=false \
    # 如果 ARM_VER=latest 则抓取 ARM 下载页解析最新版本号
    RESOLVED_ARM=$(if [ "${ARM_VER}" = "latest" ]; then \
        curl -fsSL "https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads" | \
        grep -oP 'arm-gnu-toolchain-\K[0-9]+\.[0-9]+\.rel[0-9]+(?=-x86_64-arm-none-eabi\.tar\.xz)' | \
        sort -V | tail -1; \
    else echo "${ARM_VER}"; fi) && \
    ARCHIVE="arm-gnu-toolchain-${RESOLVED_ARM}-x86_64-arm-none-eabi.tar.xz" && \
    LOCAL="/opt/local-installers/${ARCHIVE}" && \
    TMP="/tmp/${ARCHIVE}" && \
    if [ -f "$LOCAL" ]; then \
        echo "[arm-toolchain] 使用本地文件: $LOCAL" && cp "$LOCAL" "$TMP"; \
    else \
        echo "[arm-toolchain] 本地文件不存在，联网下载..." && \
        curl -fsSL "https://developer.arm.com/-/media/Files/downloads/gnu/${RESOLVED_ARM}/binrel/${ARCHIVE}" \
             -o "$TMP"; \
    fi && \
    mkdir -p /opt/arm-gnu-toolchain && \
    tar -xf "$TMP" --strip-components=1 -C /opt/arm-gnu-toolchain && \
    rm "$TMP"

# ─────────────────────────────────────────────────────────────
# CMake
# ─────────────────────────────────────────────────────────────
RUN --mount=type=bind,source=installers,target=/opt/local-installers,rw=false \
    RESOLVED_CMAKE=$(if [ "${CMAKE_VER}" = "latest" ]; then \
        curl -fsSL "https://api.github.com/repos/Kitware/CMake/releases/latest" | grep -oP '"tag_name": "v\K[0-9.]+"' | grep -oP '[0-9.]+' | head -1; \
    else echo "${CMAKE_VER}"; fi) && \
    ARCHIVE="cmake-${RESOLVED_CMAKE}-linux-x86_64.sh" && \
    LOCAL="/opt/local-installers/${ARCHIVE}" && \
    TMP="/tmp/${ARCHIVE}" && \
    if [ -f "$LOCAL" ]; then \
        echo "[cmake] 使用本地文件: $LOCAL" && cp "$LOCAL" "$TMP"; \
    else \
        echo "[cmake] 本地文件不存在，联网下载..." && \
        curl -fsSL "https://github.com/Kitware/CMake/releases/download/v${RESOLVED_CMAKE}/${ARCHIVE}" \
             -o "$TMP"; \
    fi && \
    sh "$TMP" --skip-license --prefix=/usr/local --exclude-subdir && \
    rm "$TMP"

# ─────────────────────────────────────────────────────────────
# Miniconda
# ─────────────────────────────────────────────────────────────
RUN --mount=type=bind,source=installers,target=/opt/local-installers,rw=false \
    RESOLVED_CONDA=$(if [ "${CONDA_VER}" = "latest" ]; then \
        curl -fsSL "https://repo.anaconda.com/miniconda/" | \
        grep -oP 'Miniconda3-\K[^"<]+(?=-Linux-x86_64\.sh)' | \
        grep -v 'latest' | sort -V | tail -1; \
    else echo "${CONDA_VER}"; fi) && \
    ARCHIVE="Miniconda3-${RESOLVED_CONDA}-Linux-x86_64.sh" && \
    LOCAL="/opt/local-installers/${ARCHIVE}" && \
    TMP="/tmp/${ARCHIVE}" && \
    if [ -f "$LOCAL" ]; then \
        echo "[miniconda] 使用本地文件: $LOCAL" && cp "$LOCAL" "$TMP"; \
    else \
        echo "[miniconda] 本地文件不存在，联网下载..." && \
        curl -fsSL "https://repo.anaconda.com/miniconda/${ARCHIVE}" -o "$TMP"; \
    fi && \
    bash "$TMP" -b -p /opt/conda && \
    rm "$TMP" && \
    /opt/conda/bin/conda clean -afy && \
    ln -s /opt/conda/etc/profile.d/conda.sh /etc/profile.d/conda.sh && \
    echo '. /opt/conda/etc/profile.d/conda.sh' >> /etc/bash.bashrc && \
    echo 'conda activate base' >> /etc/bash.bashrc && \
    chown -R 1000:1000 /opt/conda

# ─────────────────────────────────────────────────────────────
# code-server
# ─────────────────────────────────────────────────────────────
RUN --mount=type=bind,source=installers,target=/opt/local-installers,rw=false \
    RESOLVED_CS=$(if [ "${CS_VER}" = "latest" ]; then \
        curl -fsSL "https://api.github.com/repos/coder/code-server/releases/latest" | grep -oP '"tag_name": "v\K[0-9.]+'; \
    else echo "${CS_VER}"; fi) && \
    LOCAL="/opt/local-installers/code-server_${RESOLVED_CS}_amd64.deb" && \
    if [ -f "$LOCAL" ]; then \
        echo "[code-server] 使用本地文件: $LOCAL" && \
        dpkg -i "$LOCAL"; \
    else \
        echo "[code-server] 本地文件不存在，联网安装..." && \
        CS_FLAGS="--prefix=/usr/local" && \
        [ "${CS_VER}" != "latest" ] && CS_FLAGS="${CS_FLAGS} --version=${RESOLVED_CS}"; \
        curl -fsSL https://code-server.dev/install.sh | sh -s -- ${CS_FLAGS}; \
    fi

# ─────────────────────────────────────────────────────────────
# 桌面快捷方式、备用安装脚本
# ─────────────────────────────────────────────────────────────
COPY --chmod=0755 ci/install-cubemx.sh /usr/local/bin/install-cubemx.sh
COPY --chmod=0755 ci/install-cubemx-ui.sh /usr/local/bin/install-cubemx-ui.sh

COPY ci/STM32CubeMX.desktop /defaults/Desktop/STM32CubeMX.desktop

RUN mkdir -p /etc/cont-init.d
COPY --chmod=0755 ci/00-fix-permissions.sh /etc/cont-init.d/00-fix-permissions
COPY --chmod=0755 ci/01-fix-docker-group.sh /etc/cont-init.d/01-fix-docker-group
COPY --chmod=0755 ci/10-conda-npm-persist.sh /etc/cont-init.d/10-conda-npm-persist
COPY --chmod=0755 ci/99-cubemx-desktop.sh /etc/cont-init.d/99-cubemx-desktop

# ─────────────────────────────────────────────────────────────
# code-server 密码 cont-init 脚本
#   - 首次启动时根据 CS_PASSWORD 环境变量写入 config.yaml
#   - 若 config.yaml 已存在则跳过（保留用户修改）
# ─────────────────────────────────────────────────────────────
COPY --chmod=0755 ci/92-code-server.sh /etc/cont-init.d/92-code-server

# ─────────────────────────────────────────────────────────────
# s6 服务：code-server（随容器自动启动）
# ─────────────────────────────────────────────────────────────
COPY --chmod=0755 ci/code-server-run.sh /etc/services.d/code-server/run

# ─────────────────────────────────────────────────────────────
# 运行时 PATH（合并为单条指令，减少镜像层数）
# ─────────────────────────────────────────────────────────────
ENV PATH="/config/.npm-global/bin:/opt/arm-gnu-toolchain/bin:/opt/conda/bin:/usr/local/bin:${PATH}"