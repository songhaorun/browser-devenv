#!/usr/bin/with-contenv bash
# 已存在则跳过，避免覆盖用户自定义的快捷方式
[ -f /config/Desktop/STM32CubeMX.desktop ] && exit 0
mkdir -p /config/Desktop
chown 1000:1000 /config/Desktop
cp /defaults/Desktop/STM32CubeMX.desktop /config/Desktop/STM32CubeMX.desktop
chmod +x /config/Desktop/STM32CubeMX.desktop
chown 1000:1000 /config/Desktop/STM32CubeMX.desktop
