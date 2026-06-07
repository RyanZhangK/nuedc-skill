#!/usr/bin/env bash
# append_knowledge.sh — 知识库去重追加
# 用法: bash append_knowledge.sh <目标文件> "<新条目文本>"

set -euo pipefail

usage() {
  cat <<EOF
用法: $0 <目标文件> "<新条目文本>"

将新条目写入 references/ 下的目标文件，自动检测重复。
若与已有内容相似度 ≥ 80%，则拒绝写入新条目。

目标文件:
  problem-index     → problem-index.md
  control-patterns  → control-patterns.md
  hardware-db        → hardware-db.md
  algorithm-catalog  → algorithm-catalog.md

示例:
  $0 problem-index "|2024|A|智能搬运小车|小车,搬运,STM32|控制|..."
EOF
}

if [[ $# -lt 2 ]]; then
  usage
  exit 1
fi

target="$1"
new_entry="$2"
script_dir="$(cd "$(dirname "$0")" && pwd)"
ref_dir="$script_dir/../references"

# 映射目标文件
case "$target" in
  problem-index)
    target_file="$ref_dir/problem-index.md"
    ;;
  control-patterns)
    target_file="$ref_dir/control-patterns.md"
    ;;
  hardware-db)
    target_file="$ref_dir/hardware-db.md"
    ;;
  algorithm-catalog)
    target_file="$ref_dir/algorithm-catalog.md"
    ;;
  software-patterns)
    target_file="$ref_dir/software-patterns.md"
    ;;
  *)
    echo "未知目标文件: $target" >&2
    echo "可用: problem-index, control-patterns, hardware-db, algorithm-catalog" >&2
    exit 1
    ;;
esac

if [[ ! -f "$target_file" ]]; then
  echo "错误: 目标文件不存在: $target_file" >&2
  exit 1
fi

# 简单的去重检测：按行比对
new_entry_normalized=$(echo "$new_entry" | tr '[:upper:]' '[:lower:]' | sed 's/[[:space:]]\+/ /g')

similarity_max=0
similar_line=""
lock_fd=200

while IFS= read -r existing_line; do
  if [[ -z "${existing_line// }" ]]; then
    continue
  fi
  existing_normalized=$(echo "$existing_line" | tr '[:upper:]' '[:lower:]' | sed 's/[[:space:]]\+/ /g')

  # Jaccard 词级别相似度（直接执行，无守卫条件）
  IFS=' ' read -ra new_words <<< "$new_entry_normalized"
  IFS=' ' read -ra existing_words <<< "$existing_normalized"

  declare -A word_map
  intersection=0
  for w in "${new_words[@]}"; do
    word_map["$w"]=1
  done
  for w in "${existing_words[@]}"; do
    if [[ -n "${word_map[$w]:-}" ]]; then
      intersection=$((intersection + 1))
    fi
  done
  unset word_map

  total_unique=$((${#new_words[@]} + ${#existing_words[@]} - intersection))
  if [[ $total_unique -gt 0 ]]; then
    similarity=$(awk "BEGIN { printf \"%.0f\", ($intersection / $total_unique) * 100 }")
  else
    similarity=0
  fi

  if [[ $similarity -gt $similarity_max ]]; then
    similarity_max=$similarity
    similar_line="$existing_line"
  fi
done < "$target_file"

# 判断
if [[ $similarity_max -ge 80 ]]; then
  echo "⚠  去重拦截: 相似度 ${similarity_max}% ≥ 80%阈值"
  echo "   已有条目: $similar_line"
  echo "   新条目:   $new_entry"
  echo ""
  echo "建议: 手动合并新信息到已有条目（而非新增重复条目）"
  echo "若确实需要添加，请手动编辑: $target_file"
  exit 1
fi

# 用 flock 追加到文件末尾（防止并发写入交错）
exec {lock_fd}>>"$target_file"
flock -x "$lock_fd" -c "echo '$new_entry' >> '$target_file'" || {
  echo "错误: 无法获取文件锁: $target_file" >&2
  exit 1
}
exec {lock_fd}>&-

echo "✓ 已追加到 $target_file"
echo "  相似度: ${similarity_max}% (< 80% 阈值，通过)"

# 更新日志
log_file="$ref_dir/knowledge-update-log.md"
timestamp=$(date '+%Y-%m-%d %H:%M')

# 日志截断条件判断：仅当条目 >50 字符时追加 ...
if [[ ${#new_entry} -gt 50 ]]; then
  display_entry="${new_entry:0:50}..."
else
  display_entry="$new_entry"
fi

# 日志文件首次写入时自动初始化表头
if [[ ! -f "$log_file" ]] || ! grep -q '^|.*时间.*|' "$log_file" 2>/dev/null; then
  echo "| 时间 | 目标文件 | 操作 | 内容摘要 | 来源 | 操作者 |" >> "$log_file"
  echo "|------|---------|------|---------|------|--------|" >> "$log_file"
fi

exec {lock_fd}>>"$log_file"
flock -x "$lock_fd" -c "echo '| $timestamp | $target | 追加 | ${display_entry} | 脚本追加 | $(whoami) |' >> '$log_file'" || true
exec {lock_fd}>&-

echo "  已记录到 knowledge-update-log.md"
