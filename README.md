# BrowserDevEnv

一体化浏览器开发环境，支持 **嵌入式、Web、Python、C++、Java、Go** 等多种开发场景。无缝融合 **code-server**（浏览器 IDE）和 **webtop**（浏览器桌面），基于 [linuxserver/webtop](https://docs.linuxserver.io/images/docker-webtop/) (Ubuntu MATE) 构建。

## 核心特性

- 🎯 **双入口设计**：
  - **code-server**：轻量级浏览器 IDE，适合编码、调试、协作
  - **webtop**：完整 MATE 桌面环境，支持 GUI 应用（STM32CubeMX、IDE 等）

- 🛠️ **开箱即用的工具链**：
  - **嵌入式开发**：Arm GNU Toolchain、STM32CubeMX、GDB
  - **通用编程**：GCC/Clang、LLVM、CMake、Make
  - **多语言支持**：Python（Conda/pip）、Node.js、Java、Go
  - **容器与工具**：Docker CLI、Git

- ☁️ **云原生开发体验**：
  - 无需本地安装复杂工具链，所有依赖封装在容器内
  - 跨设备无缝切换：任何浏览器、任何操作系统都可访问
  - 持久化存储：配置、项目、扩展全部保存在宿主机卷

- 📦 **灵活配置**：所有工具版本通过 `.env` 统一管理，支持 `latest` 自动升级或固定版本复现构建


## 应用场景

| 场景 | 工具 | 说明 |
|------|------|------|
| **嵌入式开发** | ARM GCC、CMake、GDB、STM32CubeMX | STM32/ARM MCU 开发 |
| **Linux/C++** | GCC/Clang、LLVM、CMake、code-server | 系统编程、后端开发 |
| **Web 开发** | Node.js、npm、code-server、Docker | 前后端开发，容器化应用 |
| **Python 数据** | Conda、pip、Jupyter（可自装）、code-server | 数据分析、机器学习 |
| **Java 开发** | OpenJDK、Maven（可自装）、code-server | Java 后端服务 |
| **CI/CD 测试** | Docker CLI、Git、通用工具链 | 容器构建、集成测试 |
| **远程开发** | code-server + webtop | 在办公室/家里/云上统一环境 |

## 包含工具

| 工具 | 默认版本 | 构建参数 |
|------|----------|----------|
| OpenJDK | 17 | `JAVA_VER` |
| LLVM / clangd / clang-format | 22 | `LLVM_VER` |
| Arm GNU Toolchain (arm-none-eabi) | 15.2.rel1 | `ARM_VER` |
| CMake | 4.2.3 | `CMAKE_VER` |
| code-server | latest | `CS_VER` |
| Node.js | LTS（nodesource） | — |
| Miniconda3 | latest | `CONDA_VER` |
| Docker CLI（DooD） | 随宿主机 | — |
| STM32CubeMX | 手动安装 | — |

## 环境要求

| 项目 | 要求 |
|------|------|
| **操作系统** | Linux（推荐 Ubuntu 20.04+） |
| **Docker Engine** | 20.10+（需支持 `docker compose` v2） |
| **工具** | `make`、`bash`、`curl` |
| **内存** | 4GB+（推荐 8GB+） |
| **磁盘空间** | 20GB+（含镜像、工具链、数据卷） |
| **网络** | 首次构建需访问 GitHub、ARM 官网、apt 源等 |

> Windows / macOS 用户可通过 Docker Desktop + WSL2 运行，但不在主要测试范围内。

---

## 快速开始

### 0. 确认依赖

```bash
docker compose version   # 需要 v2
make --version
```

### 1. 配置 .env

```bash
cp .env.example .env
# 按需修改路径、密码和版本号
vim .env
```

以下两个路径变量可在 `.env` 中设置，也可通过宿主机环境变量设置（如写入 `/etc/environment`）。

> **推荐：** 优先使用宿主机环境变量，这样宿主机上的脚本（如 `docker run -v`）也能直接引用，无需重复配置。

| 变量 | 说明 | 示例 |
|------|------|---------|
| `DOCKER_VOLUME_PATH` | 持久化数据卷的宿主机根目录 | `/docker/volume` |
| `DOCKER_PROJECT_PATH` | Docker 项目根目录（本仓库所在位置） | `/docker` |

使用宿主机环境变量的方式：

```bash
# 写入 /etc/environment 全局生效（重新登录后生效，推荐）
echo 'DOCKER_VOLUME_PATH=/docker/volume' >> /etc/environment
echo 'DOCKER_PROJECT_PATH=/docker'       >> /etc/environment

# 或仅对当前 shell 生效
export DOCKER_VOLUME_PATH=/docker/volume
export DOCKER_PROJECT_PATH=/docker
```

若已设置宿主机环境变量，可将 `.env` 中对应的两行注释掉，避免重复维护。

### 2. 宿主机准备

```bash
# 创建持久化目录（路径与上面配置的变量一致）
mkdir -p ${DOCKER_VOLUME_PATH}/browser-devenv/{home,project,STM32CubeMX}
mkdir -p ${DOCKER_PROJECT_PATH}/browser-devenv/installers

# 让容器内用户（uid/gid 1000）可读写
chown -R 1000:1000 ${DOCKER_VOLUME_PATH} ${DOCKER_PROJECT_PATH}
```

### 3. 构建并启动

```bash
make up
```

`make up` 会自动执行 `fetch-installers.sh` 补齐缺失的安装包（ARM 工具链、CMake、Miniconda、code-server 等），再执行 `docker compose up -d --build`。如需提前离线预下载，可单独运行：

```bash
bash fetch-installers.sh
```

### 4. 访问服务

| 服务 | 地址 | 用途 | 特点 |
|------|------|------|------|
| **code-server** | http://\<IP\>:8080 | 浏览器 IDE | 轻量高效，适合编码/调试，支持扩展 |
| **webtop 桌面** | http://\<IP\>:3000 | 完整 MATE 桌面 | 支持 GUI 应用，如 STM32CubeMX、CLion 等 |

code-server 登录密码在 `.env` 的 `CS_PASSWORD` 中配置。

**何时选择哪个入口？**
- **优先 code-server**：日常编码、终端命令、Git 操作、扩展插件
- **使用 webtop 桌面**：需要 GUI 应用、拖拽操作、屏幕截图、复杂软件安装

---

## 架构设计

```mermaid
graph TD
    Browser["浏览器<br/>任何操作系统 / 任何设备"]

    Browser -->|"port 8080"| CS["code-server IDE"]
    Browser -->|"port 3000"| WT["webtop / noVNC Desktop"]

    CS --> Container
    WT --> Container

    subgraph Container["Docker Container - BrowserDevEnv / Ubuntu MATE Base"]
        subgraph Embedded["嵌入式开发"]
            E1["ARM GNU Toolchain"]
            E2["GDB"]
            E3["STM32CubeMX"]
        end
        subgraph BuildTools["编译与构建"]
            B1["GCC / Clang / LLVM"]
            B2["CMake / Make"]
        end
        subgraph Runtime["语言运行时"]
            R1["OpenJDK"]
            R2["Node.js"]
            R3["Python / Conda"]
        end
        subgraph DevTools["基础工具"]
            D1["Docker CLI"]
            D2["Git"]
            D3["code-server"]
        end
    end

    Container -->|"Volume Mount"| Volumes

    subgraph Volumes["宿主机卷 - 持久化存储"]
        V1["/config"]
        V2["/workspace/project"]
        V3["/opt/STM32CubeMX"]
    end
```

**核心设计理念：**
1. **单容器双入口**：code-server + webtop 共享同一个容器，共享工具链和项目文件
2. **持久化分离**：配置（`.config`）、项目（`project`）、应用数据（`STM32CubeMX`）分开管理
3. **Docker-out-of-Docker**：容器内可直接使用宿主机 Docker，实现嵌套容器化
4. **版本灵活性**：所有工具通过 `.env` 统一配置，支持快速升级或版本固定

---

## 目录结构

```
容器内                          宿主机
/config/              ←  $DOCKER_VOLUME_PATH/browser-devenv/home/
/workspace/project/   ←  $DOCKER_VOLUME_PATH/browser-devenv/project/
/workspace/docker/    ←  $DOCKER_PROJECT_PATH/
/opt/STM32CubeMX/     ←  $DOCKER_VOLUME_PATH/browser-devenv/STM32CubeMX/
/opt/local-installers/    ←  $DOCKER_PROJECT_PATH/browser-devenv/installers/  (只读)
```

---

## Make 命令参考

| 命令 | 等价操作 | 说明 |
|------|----------|------|
| `make up` | `fetch-installers.sh` + `docker compose up -d --build` | **常用**：补包 + 构建 + 启动 |
| `make build` | `fetch-installers.sh` + `docker compose build` | 仅构建镜像，不启动 |
| `make down` | `docker compose down` | 停止并移除容器 |
| `make logs` | `docker compose logs -f` | 跟踪容器日志 |
| `make pull` | `docker compose pull` | 拉取最新基础镜像 |
| `make installers` | `bash fetch-installers.sh` | 单独预下载所有安装包 |

修改 `.env` 后只需重新执行 `make up`，脚本会自动读取新版本号并下载缺失的安装包。

---

## 自定义构建版本

所有版本号均可在 `.env` 中统一管理，支持设为 `latest` 自动获取最新版或指定固定版本确保可复现构建：

| 变量（.env / 构建参数） | 默认值 | `latest` 检测方式 |
|------------------------|--------|-------------------|
| `JAVA_VER` | `17` | `apt-cache` 查询最高可用 JDK |
| `LLVM_VER` | `22` | 抓取 `apt.llvm.org` 解析最高稳定版本 |
| `ARM_VER` | `15.2.rel1` | 抓取 ARM 官方下载页解析最新版 |
| `CMAKE_VER` | `4.2.3` | GitHub Releases API |
| `CS_VER` | `latest` | code-server 安装脚本原生支持 |
| `CONDA_VER` | `latest` | 抓取 Anaconda 仓库页解析最新版 |

```bash
# 全部使用最新版（修改 .env）
JAVA_VER=latest
LLVM_VER=latest
ARM_VER=latest
CMAKE_VER=latest
CS_VER=latest
CONDA_VER=latest
```

或指定固定版本：

```bash
# .env 示例
JAVA_VER=21
LLVM_VER=19
ARM_VER=14.2.rel1
CMAKE_VER=3.31.0
CS_VER=4.96.4
CONDA_VER=24.11.1
```

修改 `.env` 后执行 `make up` 即可重新构建（`fetch-installers.sh` 也会自动读取同一份文件）。

---

## STM32CubeMX 安装

CubeMX 不随镜像分发，首次使用需手动安装：

1. 将 `*stm32cubemx-lin*.zip` 放入宿主机  
   `$DOCKER_PROJECT_PATH/browser-devenv/installers/`（即容器内 `/opt/local-installers/`）
2. 在桌面双击 **STM32CubeMX** 快捷方式，或在终端执行：
   ```bash
   install-cubemx.sh
   ```
3. 安装结果持久化在 `$DOCKER_VOLUME_PATH/browser-devenv/STM32CubeMX/`

---

## 常见问题

**docker socket 权限报错（permission denied）**  
`ci/01-fix-docker-group.sh` 会在每次容器启动时自动读取宿主机 socket 的 GID 并将 `abc` 加入对应组，无需手动配置。  
若仍无法执行，可查看容器日志确认脚本是否正常运行：
```bash
docker logs browser-devenv | grep fix-docker-group
```

**容器内 `docker` 命令挂载路径**  
Docker daemon 运行在宿主机，`-v` 路径由宿主机解析。使用环境变量拼接：
```bash
docker run -v ${DOCKER_VOLUME_PATH}/mydata:/data myimage
```

**`conda base` 环境安装的包不会持久化**  
`base` 环境位于镜像内的 `/opt/conda`，未挂载到宿主机卷，重建或升级镜像后在 `base` 中额外安装的包会丢失。  
**建议**：使用 `conda create -n myenv ...` 新建环境，新环境会自动创建在 `/config/.conda/envs/`（持久化卷），重建镜像后依然保留。

---

## 已知问题

**code-server Profile 存储在浏览器中，换浏览器或换设备会丢失**  
code-server 的 Profile 数据保存在浏览器本地（IndexedDB），而非容器卷。更换浏览器、使用隐私模式或从其他设备访问时，Profile 将无法读取。同时，导出 Profile 时若勾选扩展（Extensions）也会导致无法保存。  
**建议方案**：定期通过 *File → Preferences → Profiles → Export Profile* 将 Profile 导出为文件保存到本地，需要时重新导入。  
**相关上游讨论**：[coder/code-server#4212](https://github.com/coder/code-server/issues/4212) · [microsoft/vscode#288878](https://github.com/microsoft/vscode/issues/288878)

---

