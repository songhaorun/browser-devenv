#!/usr/bin/env bash
# =============================================================
# STM32CubeMX 无人值守安装脚本（手动安装备用）
# 正常情况下 CubeMX 已在 Docker 构建期间安装到 /opt/STM32CubeMX
# =============================================================
set -e

INSTALLER_DIR="/opt/local-installers"
INSTALL_DIR="/opt/STM32CubeMX"
APP_DIR="${INSTALL_DIR}/app"
DESKTOP_FILE="/config/Desktop/STM32CubeMX.desktop"

echo "========================================"
echo " STM32CubeMX 安装脚本"
echo "========================================"

# 查找 CubeMX ZIP 安装包（匹配 ST 官方 Linux 命名：*stm32cubemx-lin*.zip）
INSTALLER_ZIP=$(find "${INSTALLER_DIR}" -maxdepth 1 -iname "*stm32cubemx-lin*.zip" \
    2>/dev/null | sort -V | tail -1)

if [[ -n "${INSTALLER_ZIP}" ]]; then
    echo "发现 ZIP 安装包: ${INSTALLER_ZIP}"
    TMP_DIR=$(mktemp -d)
    trap 'rm -rf "${TMP_DIR}"' EXIT
    echo "解压到临时目录 ${TMP_DIR} ..."
    unzip -q "${INSTALLER_ZIP}" -d "${TMP_DIR}"

    INSTALLER=$(find "${TMP_DIR}" -maxdepth 1 \
        \( -name "SetupSTM32CubeMX*" -o -name "setup*cubemx*" \) \
        ! -name "*.zip" ! -name "*.html" ! -name "*.txt" \
        2>/dev/null | sort -V | tail -1)

    if [[ -z "${INSTALLER}" ]]; then
        echo "错误：ZIP 包内未找到安装程序"
        exit 1
    fi

    chmod +x "${INSTALLER}"

    rm -rf "${APP_DIR}"
    mkdir -p "${APP_DIR}"
    export JAVA_TOOL_OPTIONS="-Djava.awt.headless=true"

    # IzPack 自动安装 XML，使用从 resources/panelsOrder 提取的真实面板 ID
    # 通过 Java 反序列化 panelsOrder 确认：MXHTMLHelloPanel panelId = "readme"
    AUTO_XML=$(mktemp /tmp/cubemx-auto-XXXXXX.xml)
    cat > "${AUTO_XML}" << EOF
<AutomatedInstallation langpack="eng">
  <com.st.microxplorer.install.MXHTMLHelloPanel id="readme"/>
  <com.st.microxplorer.install.MXLicensePanel id="licence.panel"/>
  <com.st.microxplorer.install.MXAnalyticsPanel id="analytics.panel"/>
  <com.st.microxplorer.install.MXTargetPanel id="target.panel">
    <installpath>${APP_DIR}</installpath>
  </com.st.microxplorer.install.MXTargetPanel>
  <com.st.microxplorer.install.MXShortcutPanel id="shortcut.panel"/>
  <com.st.microxplorer.install.MXInstallPanel id="install.panel"/>
  <com.st.microxplorer.install.MXFinishPanel id="finish.panel"/>
</AutomatedInstallation>
EOF

    echo "正在安装到 ${APP_DIR} ..."
    "${INSTALLER}" "${AUTO_XML}"
    EXIT_CODE=$?
    rm -f "${AUTO_XML}"

    if [[ ! -f "${APP_DIR}/STM32CubeMX" ]]; then
        echo "错误：安装失败（exit=${EXIT_CODE}），目录 ${APP_DIR} 中未找到可执行文件"
        exit 1
    fi

else
    echo ""
    echo "错误：在 ${INSTALLER_DIR} 中未找到 STM32CubeMX 安装包"
    echo "  放置 *stm32cubemx-lin*.zip 即可"
    exit 1
fi

if [[ ! -f "${APP_DIR}/STM32CubeMX" ]]; then
    echo "警告：未找到 ${APP_DIR}/STM32CubeMX，请检查安装日志"
    exit 1
fi

# 更新桌面快捷方式
mkdir -p "$(dirname ${DESKTOP_FILE})"
cat > "${DESKTOP_FILE}" << 'EOF'
[Desktop Entry]
Version=1.0
Type=Application
Name=STM32CubeMX
Comment=STM32 Cube MX Configuration Tool
Exec=/opt/STM32CubeMX/app/STM32CubeMX
Path=/opt/STM32CubeMX/app
Icon=/opt/STM32CubeMX/app/help/STM32CubeMX.ico
Terminal=false
Categories=Development;EmbeddedDevelopment;
StartupNotify=true
EOF
chmod +x "${DESKTOP_FILE}"
chown 1000:1000 "${DESKTOP_FILE}" 2>/dev/null || true

echo ""
echo "========================================"
echo " 安装完成！可执行文件：${APP_DIR}/STM32CubeMX"
echo "========================================"
