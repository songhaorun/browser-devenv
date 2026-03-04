#!/usr/bin/with-contenv bash
# 首次启动时写入 code-server 基础配置
# 密码通过 CS_PASSWORD 环境变量由 docker-compose 直接传递，无需写入此文件
# 若 config.yaml 已存在则跳过，保留用户的手动修改

CS_CONFIG="/config/.config/code-server/config.yaml"

if [ ! -f "$CS_CONFIG" ]; then
    mkdir -p "$(dirname "$CS_CONFIG")"

    cat > "$CS_CONFIG" <<EOF
auth: password
password: ${CS_PASSWORD:-changeme}
cert: false
EOF

    chown -R 1000:1000 /config/.config
    echo "[code-server] 配置文件已创建：$CS_CONFIG"
else
    echo "[code-server] 配置文件已存在，跳过初始化"
fi
