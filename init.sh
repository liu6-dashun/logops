#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

echo "==> 检查运行环境"
for cmd in bash docker awk sed grep; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "缺少命令: $cmd" >&2
    exit 1
  fi
done

if ! docker compose version >/dev/null 2>&1; then
  echo "缺少 docker compose 插件" >&2
  exit 1
fi

echo "==> 创建项目目录"
mkdir -p data/logs out conf

echo "==> 检查日志目录"
if [[ ! -f data/logs/access.log ]]; then
  echo "提示: 未发现 data/logs/access.log，请放入 Nginx 日志文件"
fi

echo "==> 生成 .env"
if [[ ! -f .env ]]; then
  cat > .env <<'ENV'
WEB_PORT=8080
LOG_FILE=data/logs/access.log
TOP_N=5
ENV
  echo "已创建 .env"
else
  echo ".env 已存在，保留原配置"
fi

echo "==> 初始化完成"
