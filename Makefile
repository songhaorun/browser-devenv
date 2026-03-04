.PHONY: help build up down logs pull installers

help:  ## 显示可用目标说明
	@grep -E '^[a-zA-Z_-]+:.*##' $(MAKEFILE_LIST) | awk 'BEGIN{FS=":.*##"}; {printf "  %-12s %s\n", $$1, $$2}'

build: installers  ## 仅构建镜像（不启动）
	docker compose build

up: installers  ## 构建并后台启动容器
	docker compose up -d --build

down:  ## 停止并移除容器
	docker compose down

logs:  ## 跟踪容器日志
	docker compose logs -f

pull:  ## 拉取基础镜像最新版
	docker compose pull

# 确保所有本地安装包就绪，再进行构建
installers:  ## 预下载所有工具链安装包
	@bash fetch-installers.sh
