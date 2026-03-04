#!/usr/bin/with-contenv bash
# =============================================================
# 容器启动时自动对齐 docker socket 的 GID
#   - 读取宿主机挂入的 /var/run/docker.sock 的实际 GID
#   - 在容器内创建（或复用）该 GID 对应的组
#   - 将 abc 用户加入该组
# 效果等同于 docker-compose group_add，但同时修改了用户的
# 附加组记录，保证 exec 进入容器后 `docker` 命令也可用。
# =============================================================
set -euo pipefail

SOCK="/var/run/docker.sock"

if [ ! -S "${SOCK}" ]; then
    echo "[01-fix-docker-group] docker socket 不存在，跳过"
    exit 0
fi

DOCKER_GID=$(stat -c '%g' "${SOCK}")

# 若容器内已有该 GID 的组则直接复用，否则新建
if getent group "${DOCKER_GID}" > /dev/null 2>&1; then
    GROUP_NAME=$(getent group "${DOCKER_GID}" | cut -d: -f1)
    echo "[01-fix-docker-group] 复用已有组: ${GROUP_NAME}(gid=${DOCKER_GID})"
else
    GROUP_NAME="docker-host"
    groupadd -g "${DOCKER_GID}" "${GROUP_NAME}"
    echo "[01-fix-docker-group] 新建组: ${GROUP_NAME}(gid=${DOCKER_GID})"
fi

# 将 abc 加入该组（幂等：已是成员则跳过）
if id -nG abc | tr ' ' '\n' | grep -qx "${GROUP_NAME}"; then
    echo "[01-fix-docker-group] abc 已是 ${GROUP_NAME} 成员，跳过"
else
    usermod -aG "${GROUP_NAME}" abc
    echo "[01-fix-docker-group] abc 已加入 ${GROUP_NAME}"
fi
