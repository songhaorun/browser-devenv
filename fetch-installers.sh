#!/usr/bin/env bash
# =============================================================
# 预下载构建所需的本地安装包到 installers/ 目录
# 已存在的文件自动跳过，确保离线构建可用
# 用法：bash fetch-installers.sh
# =============================================================
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALLERS_DIR="${SCRIPT_DIR}/installers"
ENV_FILE="${SCRIPT_DIR}/.env"

mkdir -p "${INSTALLERS_DIR}"

# ─── 从 .env 读取版本号（环境变量已设置则优先使用）──────────
if [ -f "${ENV_FILE}" ]; then
    # 仅导出尚未在环境中定义的变量，避免覆盖调用者传入的值
    while IFS= read -r line || [ -n "${line}" ]; do
        # 跳过注释和空行
        [[ "${line}" =~ ^[[:space:]]*# ]] && continue
        [[ -z "${line//[[:space:]]/}" ]] && continue
        key="${line%%=*}"
        # 只在该变量未被环境设置时才从 .env 导入
        if [ -z "${!key+x}" ]; then
            export "${line?}"
        fi
    done < "${ENV_FILE}"
fi

# 最终兜底默认值（.env 缺失时仍可运行）
ARM_VER="${ARM_VER:-15.2.rel1}"
CMAKE_VER="${CMAKE_VER:-4.2.3}"
CONDA_VER="${CONDA_VER:-latest}"
CS_VER="${CS_VER:-latest}"

echo "版本信息（来自 .env）："
echo "  ARM_VER   = ${ARM_VER}"
echo "  CMAKE_VER = ${CMAKE_VER}"
echo "  CONDA_VER = ${CONDA_VER}"
echo "  CS_VER    = ${CS_VER}"
echo ""

# ─── 下载函数（已存在则跳过；输出写入日志文件，供并行调用）──
# 用法：download <文件名> <URL> <日志文件>
# 进度写入独立状态文件（.st），供主进程轮询展示
download() {
    local name="$1"
    local url="$2"
    local log="$3"
    local file="${INSTALLERS_DIR}/${name}"

    if [ -f "${file}" ]; then
        echo "SKIP" > "${log}.st"
        return 0
    fi

    # HEAD 请求获取文件总大小（支持重定向；失败写 0）    local total
    total=$(curl -fsSLI "${url}" 2>/dev/null \
        | grep -i '^content-length:' | tail -1 \
        | awk '{print $2}' | tr -d '\r') || true
    echo "${total:-0}" > "${log}.sz"

    echo "DOWNLOADING" > "${log}.st"
    if curl -fsSL -o "${file}.tmp" "${url}" 2>> "${log}" \
       && mv "${file}.tmp" "${file}"; then
        echo "DONE" > "${log}.st"
    else
        rm -f "${file}.tmp"
        echo "FAIL" > "${log}.st"
        return 1
    fi
}

# ─── ARM GNU Toolchain ───────────────────────────────────────
if [ "${ARM_VER}" = "latest" ]; then
    echo "[解析] 正在获取 ARM 工具链最新版本号..."
    ARM_VER=$(curl -fsSL "https://developer.arm.com/downloads/-/arm-gnu-toolchain-downloads" | \
        grep -oP 'arm-gnu-toolchain-\K[0-9]+\.[0-9]+\.rel[0-9]+(?=-x86_64-arm-none-eabi\.tar\.xz)' | \
        sort -V | tail -1)
    echo "[解析] ARM_VER = ${ARM_VER}"
    echo ""
fi
ARM_ARCHIVE="arm-gnu-toolchain-${ARM_VER}-x86_64-arm-none-eabi.tar.xz"

# ─── CMake ───────────────────────────────────────────────────
if [ "${CMAKE_VER}" = "latest" ]; then
    echo "[解析] 正在获取 CMake 最新版本号..."
    CMAKE_VER=$(curl -fsSL "https://api.github.com/repos/Kitware/CMake/releases/latest" | \
        grep -oP '"tag_name": "v\K[0-9.]+')
    echo "[解析] CMAKE_VER = ${CMAKE_VER}"
    echo ""
fi
CMAKE_ARCHIVE="cmake-${CMAKE_VER}-linux-x86_64.sh"

# ─── Miniconda ───────────────────────────────────────────────
if [ "${CONDA_VER}" = "latest" ]; then
    echo "[解析] 正在获取 Miniconda 最新版本号..."
    CONDA_VER=$(curl -fsSL "https://repo.anaconda.com/miniconda/" | \
        grep -oP 'Miniconda3-\K[^"<]+(?=-Linux-x86_64\.sh)' | \
        grep -v 'latest' | sort -V | tail -1)
    echo "[解析] CONDA_VER = ${CONDA_VER}"
    echo ""
fi
CONDA_ARCHIVE="Miniconda3-${CONDA_VER}-Linux-x86_64.sh"

# ─── code-server ─────────────────────────────────────────────
if [ "${CS_VER}" = "latest" ]; then
    echo "[解析] 正在获取 code-server 最新版本号..."
    CS_VER=$(curl -fsSL "https://api.github.com/repos/coder/code-server/releases/latest" | \
        grep -oP '"tag_name": "v\K[0-9.]+')
    echo "[解析] CS_VER = ${CS_VER}"
    echo ""
fi
CS_ARCHIVE="code-server_${CS_VER}_amd64.deb"

# ─── 并行下载所有安装包 ──────────────────────────────────────
LOG_DIR=$(mktemp -d)

# 清理函数：先终止所有后台任务，再删目录和残留 .tmp 文件
cleanup() {
    # 终止仍在运行的后台下载进程
    for _pid in "${TASK_PIDS[@]:-}"; do
        kill "${_pid}" 2>/dev/null || true
    done
    # 等待子进程退出，避免僵尸进程
    wait 2>/dev/null || true
    # 删除临时日志目录
    rm -rf "${LOG_DIR}"
    # 清理下载中断留下的 .tmp 文件
    rm -f "${INSTALLERS_DIR}"/*.tmp
}
trap 'cleanup' EXIT

# 用平行索引数组替代关联数组，避免 set -u 的兼容性问题
TASK_KEYS=(arm cmake conda cs)
TASK_LABELS=("arm  " "cmake" "conda" "cs   ")
TASK_FILES=(
    "${ARM_ARCHIVE}"
    "${CMAKE_ARCHIVE}"
    "${CONDA_ARCHIVE}"
    "${CS_ARCHIVE}"
)
TASK_URLS=(
    "https://developer.arm.com/-/media/Files/downloads/gnu/${ARM_VER}/binrel/${ARM_ARCHIVE}"
    "https://github.com/Kitware/CMake/releases/download/v${CMAKE_VER}/${CMAKE_ARCHIVE}"
    "https://repo.anaconda.com/miniconda/${CONDA_ARCHIVE}"
    "https://github.com/coder/code-server/releases/download/v${CS_VER}/${CS_ARCHIVE}"
)

# 启动后台下载（临时关闭 set -e，避免子进程退出码误触发主进程退出）
TASK_PIDS=()
set +e
for i in 0 1 2 3; do
    download "${TASK_FILES[$i]}" "${TASK_URLS[$i]}" "${LOG_DIR}/${TASK_KEYS[$i]}.log" &
    TASK_PIDS[$i]=$!
done
set -e

# ─── 多行进度显示（4行，ANSI光标回退原地更新）───────────────
COLS=$(tput cols 2>/dev/null || echo 100)

# 将字节数转为可读大小字符串
human_size() {
    local bytes="$1"
    if   [ "${bytes}" -ge 1073741824 ]; then
        awk "BEGIN{printf \"%.1f GB\", ${bytes}/1073741824}"
    elif [ "${bytes}" -ge 1048576 ]; then
        awk "BEGIN{printf \"%.1f MB\", ${bytes}/1048576}"
    elif [ "${bytes}" -ge 1024 ]; then
        awk "BEGIN{printf \"%.0f KB\", ${bytes}/1024}"
    else
        echo "${bytes} B"
    fi
}

draw_progress() {
    local i log st sz status total bytes size total_str label file line
    for i in 0 1 2 3; do
        log="${LOG_DIR}/${TASK_KEYS[$i]}.log"
        label="${TASK_LABELS[$i]}"
        file="${TASK_FILES[$i]}"
        status=$(cat "${log}.st" 2>/dev/null || true)
        case "${status}" in
            SKIP) line="[${label}] ✓ 已存在  ${file}" ;;
            DONE) line="[${label}] ✓ 完成    ${file}" ;;
            FAIL) line="[${label}] ✗ 失败    ${file}" ;;
            DOWNLOADING)
                bytes=$(stat -c%s "${INSTALLERS_DIR}/${file}.tmp" 2>/dev/null || echo 0)
                total=$(cat "${log}.sz" 2>/dev/null || echo 0)
                size=$(human_size "${bytes}")
                if [ "${total}" -gt 0 ] 2>/dev/null; then
                    total_str=$(human_size "${total}")
                    line="[${label}] ⬇ ${size} / ${total_str}  ${file}"
                elif [ "${bytes}" -gt 0 ]; then
                    line="[${label}] ⬇ ${size}  ${file}"
                else
                    line="[${label}] ⏳ 连接中...  ${file}"
                fi ;;
            *)  line="[${label}] 等待中..." ;;
        esac
        printf "%-${COLS}s\n" "${line:0:${COLS}}"
    done
}

# 初始绘制 4 行
draw_progress

while true; do
    done_count=0
    for i in 0 1 2 3; do
        status=$(cat "${LOG_DIR}/${TASK_KEYS[$i]}.log.st" 2>/dev/null || true)
        if [[ "${status}" != "DOWNLOADING" && -n "${status}" ]]; then
            done_count=$((done_count + 1))
        fi
    done
    printf '\033[4A'
    draw_progress
    [ "${done_count}" -eq 4 ] && break
    sleep 0.3
done

# ─── 等待所有子进程并收集退出码 ──────────────────────────────
FAILED=0
for i in 0 1 2 3; do
    if ! wait "${TASK_PIDS[$i]}"; then
        FAILED=$((FAILED + 1))
        echo ""
        echo "── ${TASK_FILES[$i]} 错误日志 ──"
        cat "${LOG_DIR}/${TASK_KEYS[$i]}.log" 2>/dev/null || true
    fi
done

if [ "${FAILED}" -gt 0 ]; then
    echo ""
    echo "错误：${FAILED} 个文件下载失败，请检查网络或版本号"
    exit 1
fi

echo "========================================"
echo " 所有文件已就绪："
ls -lh "${INSTALLERS_DIR}"
echo "========================================"
