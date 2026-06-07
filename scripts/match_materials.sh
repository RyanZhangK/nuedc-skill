#!/usr/bin/env bash
# match_materials.sh — 器件清单相似度匹配
# 用法: bash match_materials.sh "<器件清单文本>" [Top-N]

set -euo pipefail

usage() {
  cat <<EOF
用法: $0 "<器件清单文本>" [Top-N]

将输入的器件清单与 problem-index.md 中各年的清单指纹做交集计算，
输出相似度排名。器件清单文本中用逗号分隔各器件。

示例:
  $0 "直流电机,编码器,摄像头,STM32,超声波"
  $0 "舵机,摄像头,平板,小球,STM32,电源" 3
EOF
}

if [[ $# -lt 1 ]]; then
  usage
  exit 1
fi

materials="$1"
top_n="${2:-5}"
script_dir="$(cd "$(dirname "$0")" && pwd)"
index_file="$script_dir/../references/problem-index.md"

if [[ ! -f "$index_file" ]]; then
  echo "错误: 索引文件不存在: $index_file" >&2
  exit 1
fi

# 解析用户输入的器件清单为数组
IFS=',' read -ra user_devices <<< "$materials"
# 去除空白
for i in "${!user_devices[@]}"; do
  user_devices[$i]=$(echo "${user_devices[$i]}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//' | tr '[:upper:]' '[:lower:]')
done

echo "=== 输入器件清单 (${#user_devices[@]} 项) ==="
printf "  %s\n" "${user_devices[@]}"
echo ""
echo "=== Top-$top_n 相似历年清单 ==="
echo ""

tmpfile=$(mktemp)
trap 'rm -f "$tmpfile"' EXIT

current_year=""
while IFS= read -r line; do
  # 追踪年份标题
  if [[ "$line" =~ ^##[[:space:]]+([0-9]{4}) ]]; then
    current_year="${BASH_REMATCH[1]}"
    continue
  fi
  if [[ "$line" =~ ^\|.*\|.*\|.*\|.*\|.*\|$ ]] && [[ ! "$line" =~ ^\|[-[:space:]]+\| ]] && [[ ! "$line" =~ 题号 ]]; then
    # 提取第6列（清单指纹）
    fingerprint=$(echo "$line" | awk -F'|' '{gsub(/^[[:space:]]+|[[:space:]]+$/, "", $6); print $6}')
    fingerprint_lower=$(echo "$fingerprint" | tr '[:upper:]' '[:lower:]')

    if [[ -z "$fingerprint" || "$fingerprint" == "—" || "$fingerprint" == "清单指纹" ]]; then
      continue
    fi

    # 计算交集（用户清单器件在指纹中出现的数量）
    intersection=0
    union="${#user_devices[@]}"
    matched=""
    missing=""

    for dev in "${user_devices[@]}"; do
      if echo "$fingerprint_lower" | grep -q "$dev" 2>/dev/null; then
        intersection=$((intersection + 1))
        matched="$matched, $dev"
      else
        missing="$missing, $dev"
      fi
    done

    # 指纹中的器件数（估计）
    IFS=',' read -ra fp_devices <<< "$fingerprint"
    fp_count=${#fp_devices[@]}
    union=$(( ${#user_devices[@]} + fp_count - intersection ))

    if [[ $intersection -gt 0 ]]; then
      # Jaccard 相似度
      similarity=$(awk "BEGIN { printf \"%.0f\", ($intersection / $union) * 100 }")
      matched=$(echo "$matched" | sed 's/^, //')
      missing=$(echo "$missing" | sed 's/^, //')

      # 年份使用章节标题
      year="$current_year"
      echo "$similarity|$year|匹配:[$matched]|缺失:[$missing]|$fingerprint" >> "$tmpfile"
    fi
  fi
done < "$index_file"

if [[ ! -s "$tmpfile" ]]; then
  echo "未找到相似清单。建议触发网络搜索。"
  exit 0
fi

sort -t'|' -k1 -nr "$tmpfile" | head -n "$top_n" | while IFS='|' read -r sim year matched_str missing_str fp; do
  echo "相似度: ${sim}% | ${year}"
  echo "  ${matched_str}"
  echo "  ${missing_str}"
  echo ""
done

echo "--- 相似度越高，该年赛题方向参考价值越大 ---"
