#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

ALERT_FILE="out/alert.log"
mkdir -p out

DISK_THRESHOLD=80
MEM_THRESHOLD=90
CONTAINER_NAME="logops-web"
FAILED=0

log_alert() {
  local message="$1"
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $message" | tee -a "$ALERT_FILE"
  FAILED=1
}

echo "==> 检查磁盘使用率"
DISK_USE=$(df -P "$PROJECT_DIR" | awk 'NR==2 {gsub(/%/, "", $5); print $5}')
echo "当前磁盘使用率: ${DISK_USE}%"
if [[ "$DISK_USE" -ge "$DISK_THRESHOLD" ]]; then
  log_alert "磁盘使用率 ${DISK_USE}%，超过阈值 ${DISK_THRESHOLD}%"
fi

echo "==> 检查内存使用率"
MEM_TOTAL=$(awk '/MemTotal/ {print $2}' /proc/meminfo)
MEM_AVAILABLE=$(awk '/MemAvailable/ {print $2}' /proc/meminfo)
MEM_USE=$(( (MEM_TOTAL - MEM_AVAILABLE) * 100 / MEM_TOTAL ))
echo "当前内存使用率: ${MEM_USE}%"
if [[ "$MEM_USE" -ge "$MEM_THRESHOLD" ]]; then
  log_alert "内存使用率 ${MEM_USE}%，超过阈值 ${MEM_THRESHOLD}%"
fi

echo "==> 检查 Web 容器状态"
if ! docker ps --format '{{.Names}}' | grep -qx "$CONTAINER_NAME"; then
  log_alert "容器 $CONTAINER_NAME 未运行"
else
  STATUS=$(docker inspect -f '{{.State.Status}}' "$CONTAINER_NAME")
  HEALTH=$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}unknown{{end}}' "$CONTAINER_NAME")
  echo "容器状态: $STATUS，健康状态: $HEALTH"

  if [[ "$STATUS" != "running" ]]; then
    log_alert "容器 $CONTAINER_NAME 状态异常: $STATUS"
  fi

  if [[ "$HEALTH" == "unhealthy" ]]; then
    log_alert "容器 $CONTAINER_NAME 健康检查失败"
  fi
fi

if [[ "$FAILED" -ne 0 ]]; then
  echo "检查发现异常，详情见 $ALERT_FILE"
  exit 1
fi

echo "所有检查通过"
exit 0
