#!/usr/bin/env bash
set -euo pipefail

LOG_FILE=""
TOP_N=5
OUT_DIR="out"

usage() {
  cat <<'USAGE'
用法: analyze.sh -log <日志文件> [--top N] [--out <输出目录>]

参数:
  -log <文件>   Nginx combined 日志文件
  --top <N>     TOP URL 数量，默认 5
  --out <目录>  报告输出目录，默认 out
  --help        显示帮助
USAGE
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    -log)
      LOG_FILE="$2"
      shift 2
      ;;
    --top)
      TOP_N="$2"
      shift 2
      ;;
    --out)
      OUT_DIR="$2"
      shift 2
      ;;
    --help|-h)
      usage
      exit 0
      ;;
    *)
      echo "未知参数: $1" >&2
      usage >&2
      exit 2
      ;;
  esac
done

if [[ -z "$LOG_FILE" ]]; then
  echo "错误: 必须指定 -log 参数" >&2
  usage >&2
  exit 2
fi

if [[ ! -f "$LOG_FILE" ]]; then
  echo "错误: 日志文件不存在: $LOG_FILE" >&2
  exit 2
fi

if ! [[ "$TOP_N" =~ ^[0-9]+$ ]] || [[ "$TOP_N" -lt 1 ]]; then
  echo "错误: --top 必须是正整数" >&2
  exit 2
fi

mkdir -p "$OUT_DIR"

REPORT="$OUT_DIR/report.md"
CSV="$OUT_DIR/summary.csv"
TMP_DIR="$(mktemp -d)"
trap 'rm -rf "$TMP_DIR"' EXIT

TOTAL=$(awk 'END {print NR}' "$LOG_FILE")
UNIQUE_IPS=$(awk '{print $1}' "$LOG_FILE" | sort -u | wc -l)

awk '{print $7}' "$LOG_FILE" | sort | uniq -c | sort -nr > "$TMP_DIR/urls.txt"
awk '{print $9}' "$LOG_FILE" | sort | uniq -c | sort -k2,2n > "$TMP_DIR/status.txt"
awk '$9 >= 500 {print $1, $4, $7, $9}' "$LOG_FILE" > "$TMP_DIR/errors.txt"
awk '{hour=substr($4,14,2); count[hour]++} END {for (h in count) print h, count[h]}' "$LOG_FILE" | sort > "$TMP_DIR/hours.txt"

{
  echo "指标,数值"
  echo "总请求数,$TOTAL"
  echo "独立IP数,$UNIQUE_IPS"
  echo ""
  echo "URL,请求次数"
  awk '{print $2 "," $1}' "$TMP_DIR/urls.txt" | head -n "$TOP_N"
  echo ""
  echo "状态码,次数"
  awk '{print $2 "," $1}' "$TMP_DIR/status.txt"
  echo ""
  echo "小时,请求次数"
  awk '{print $1 "," $2}' "$TMP_DIR/hours.txt"
} > "$CSV"

{
  echo "# Nginx 日志分析报告"
  echo ""
  echo "- 日志文件：\`$LOG_FILE\`"
  echo "- 生成时间：$(date '+%Y-%m-%d %H:%M:%S')"
  echo ""
  echo "## 一、总体指标"
  echo ""
  echo "| 指标 | 数值 |"
  echo "| --- | ---: |"
  echo "| 总请求数 | $TOTAL |"
  echo "| 独立 IP 数 | $UNIQUE_IPS |"
  echo ""
  echo "## 二、TOP $TOP_N URL"
  echo ""
  echo "| 排名 | URL | 请求次数 |"
  echo "| ---: | --- | ---: |"
  awk -v top_n="$TOP_N" 'NR<=top_n {printf "| %d | %s | %d |\n", NR, $2, $1}' "$TMP_DIR/urls.txt"
  echo ""
  echo "## 三、状态码分布"
  echo ""
  echo "| 状态码 | 次数 |"
  echo "| ---: | ---: |"
  awk '{printf "| %s | %d |\n", $2, $1}' "$TMP_DIR/status.txt"
  echo ""
  echo "## 四、5xx 错误明细"
  echo ""
  if [[ -s "$TMP_DIR/errors.txt" ]]; then
    echo "| IP | 时间 | URL | 状态码 |"
    echo "| --- | --- | --- | ---: |"
    awk '{printf "| %s | %s | %s | %s |\n", $1, $2, $3, $4}' "$TMP_DIR/errors.txt"
  else
    echo "未发现 5xx 错误。"
  fi
  echo ""
  echo "## 五、按小时请求趋势"
  echo ""
  echo "| 小时 | 请求次数 |"
  echo "| ---: | ---: |"
  awk '{printf "| %s | %d |\n", $1, $2}' "$TMP_DIR/hours.txt"
  echo ""
} > "$REPORT"

echo "分析完成：$REPORT"
echo "汇总数据：$CSV"
