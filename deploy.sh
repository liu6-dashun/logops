#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")"

# 读取配置
if [ -f .env ]; then
  set -a
  source .env
  set +a
fi

WEB_PORT="${WEB_PORT:-8080}"
LOG_FILE="${LOG_FILE:-data/logs/access.log}"
TOP_N="${TOP_N:-5}"

echo "==> 1. 检查依赖"
command -v docker >/dev/null || { echo "缺少 docker"; exit 1; }
docker compose version >/dev/null || { echo "缺少 docker compose"; exit 1; }

echo "==> 2. 生成分析报告"
./analyze.sh -log "$LOG_FILE" --top "$TOP_N" --out out

echo "==> 3. 构建并启动容器"
docker compose up -d --build

echo "==> 4. 等待容器健康检查"
TIMEOUT=120
ELAPSED=0
STATUS="starting"

while [ "$ELAPSED" -lt "$TIMEOUT" ]; do
  STATUS=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' logops-web 2>/dev/null || echo "missing")

  if [ "$STATUS" = "healthy" ]; then
    echo "容器健康检查通过"
    break
  fi

  if [ "$STATUS" = "unhealthy" ] || [ "$STATUS" = "exited" ]; then
    echo "容器状态异常：$STATUS"
    docker compose logs --tail=100 web
    exit 1
  fi

  sleep 2
  ELAPSED=$((ELAPSED + 2))
done

if [ "$STATUS" != "healthy" ]; then
  echo "等待健康检查超时，当前状态：$STATUS"
  docker compose logs --tail=100 web
  exit 1
fi

echo "==> 5. 部署完成"
echo "访问地址：http://localhost:${WEB_PORT}"
echo "报告地址：http://localhost:${WEB_PORT}/report/report.md"
