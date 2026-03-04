#!/usr/bin/with-contenv bash
# 修正不在 /config 下的挂载目录权限
# linuxserver 已自动处理 /config，此脚本补充其他挂载点

# /workspace 根目录及 project 子目录（abc 用户需要读写）
mkdir -p /workspace/project
chown 1000:1000 /workspace /workspace/project

# STM32CubeMX 数据目录（abc 用户需要读写）
if [ -d /opt/STM32CubeMX ] && [ "$(stat -c %u /opt/STM32CubeMX)" != "1000" ]; then
    chown -R 1000:1000 /opt/STM32CubeMX
fi

# /workspace/docker 实际指向宿主机 /docker，在宿主机将其所有者设为 1000:1000
# 容器内 abc uid/gid=1000，无需额外处理
