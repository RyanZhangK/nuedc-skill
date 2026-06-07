#!/usr/bin/env bash
# index_search.sh — 在题目索引中按关键词搜索
# 用法: bash index_search.sh "<关键词>" [显示条数]

set -euo pipefail

usage() {
  cat <<EOF
用法: $0 "<关键词>" [Top-N]

在 references/problem-index.md 中搜索匹配的历年题目，
按相关度排序输出 Top-N 条。

示例:
  $0 "小车 循迹"
  $0 "板球 视觉" 3
EOF
}

if [[ $# -lt 1 ]]; then
  usage
  exit 1
fi

keywords="$1"
top_n="${2:-5}"
script_dir="$(cd "$(dirname "$0")" && pwd)"
index_file="$script_dir/../references/problem-index.md"

if [[ ! -f "$index_file" ]]; then
  echo "错误: 索引文件不存在: $index_file" >&2
  exit 1
fi

# 将关键词拆分为数组，过滤空字符串
IFS=' ' read -ra kw_array_raw <<< "$keywords"
kw_array=()
for kw in "${kw_array_raw[@]}"; do
  [[ -z "$kw" ]] && continue
  kw_array+=("$kw")
done

if [[ ${#kw_array[@]} -eq 0 ]]; then
  echo "错误: 请提供至少一个搜索关键词" >&2
  exit 1
fi

echo "=== 搜索关键词: $keywords ==="
echo "=== Top-$top_n 匹配结果 ==="
echo ""

# 为每个关键词匹配计分
tmpfile=$(mktemp)
trap 'rm -f "$tmpfile"' EXIT

while IFS= read -r line; do
  # 只处理表格行（包含 | 的行）
  if [[ "$line" =~ ^\| ]]; then
    score=0
    line_lower=$(echo "$line" | tr '[:upper:]' '[:lower:]')
    for kw in "${kw_array[@]}"; do
      [[ -z "$kw" ]] && continue
      kw_lower=$(echo "$kw" | tr '[:upper:]' '[:lower:]')
      # 使用 -F 固定字符串匹配，防止正则元字符误匹配
      count=$(set +o pipefail; echo "$line_lower" | grep -oF "$kw_lower" 2>/dev/null | wc -l | tr -d ' '; true)
      count=${count:-0}
      score=$((score + count))
    done
    if [[ $score -gt 0 ]]; then
      echo "$score|$line" >> "$tmpfile"
    fi
  fi
done < "$index_file"

if [[ ! -s "$tmpfile" ]]; then
  echo "未找到匹配的题目。建议："
  echo "  1. 尝试更宽泛的关键词（如将被控对象名改为赛道名）"
  echo "  2. 触发网络搜索补充本地索引"
  echo "  3. 手动添加该题目到 problem-index.md"
  exit 0
fi

# 按分数降序排列，取 Top-N
sort -t'|' -k1 -nr "$tmpfile" | head -n "$top_n" | while IFS='|' read -r score line; do
  echo "[相关度: $score] $line"
done

echo ""
echo "--- 若命中不足 3 条，建议用 WebSearch 补充 ---"
