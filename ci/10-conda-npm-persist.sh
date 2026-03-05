#!/usr/bin/with-contenv bash
# 首次启动时将 conda envs/pkgs 和 npm 全局包目录重定向到 /config（持久化 volume）
# 若配置文件已存在则跳过，保留用户的手动修改

# ─────────────────────────────────────────────────────────────
# Conda：将新建 env 的默认目录指向 /config/.conda/envs
# ─────────────────────────────────────────────────────────────
CONDARC="/config/.condarc"
CONDA_ENVS_DIR="/config/.conda/envs"
CONDA_PKGS_DIR="/config/.conda/pkgs"

mkdir -p "$CONDA_ENVS_DIR" "$CONDA_PKGS_DIR"
chown -R 1000:1000 /config/.conda

if [ ! -f "$CONDARC" ]; then
    cat > "$CONDARC" <<EOF
envs_dirs:
  - ${CONDA_ENVS_DIR}
pkgs_dirs:
  - ${CONDA_PKGS_DIR}
EOF
    chown 1000:1000 "$CONDARC"
    echo "[conda-persist] .condarc 已创建：envs → ${CONDA_ENVS_DIR}"
else
    echo "[conda-persist] .condarc 已存在，跳过"
fi

# ─────────────────────────────────────────────────────────────
# npm：将全局包安装目录重定向到 /config/.npm-global
# ─────────────────────────────────────────────────────────────
NPMRC="/config/.npmrc"
NPM_GLOBAL_DIR="/config/.npm-global"

mkdir -p "$NPM_GLOBAL_DIR"
chown -R 1000:1000 "$NPM_GLOBAL_DIR"

if [ ! -f "$NPMRC" ]; then
    echo "prefix=${NPM_GLOBAL_DIR}" > "$NPMRC"
    chown 1000:1000 "$NPMRC"
    echo "[npm-persist] .npmrc 已创建：prefix → ${NPM_GLOBAL_DIR}"
else
    echo "[npm-persist] .npmrc 已存在，跳过"
fi
