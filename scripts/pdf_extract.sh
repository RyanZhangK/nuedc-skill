#!/usr/bin/env bash
# pdf_extract.sh — 提取 PDF 文本内容
# 依赖: pdftotext (poppler-utils)
# 用法: bash pdf_extract.sh <input.pdf> [output.txt]

set -euo pipefail

usage() {
  cat <<EOF
用法: $0 <input.pdf> [output.txt]

提取 PDF 文件的文本内容并输出到文件或 stdout。

示例:
  $0 2023电赛C题.pdf
  $0 2023电赛C题.pdf output.txt
EOF
}

if [[ $# -lt 1 ]]; then
  usage
  exit 1
fi

input_pdf="$1"
output_file="${2:-}"

if [[ ! -f "$input_pdf" ]]; then
  echo "错误: 文件不存在: $input_pdf" >&2
  exit 1
fi

if ! command -v pdftotext &>/dev/null; then
  echo "错误: 未安装 pdftotext。请安装 poppler-utils:" >&2
  echo "  Arch: sudo pacman -S poppler" >&2
  echo "  Ubuntu: sudo apt install poppler-utils" >&2
  exit 1
fi

if [[ -n "$output_file" ]]; then
  pdftotext -layout "$input_pdf" "$output_file"
  echo "提取完成: $output_file"
else
  pdftotext -layout "$input_pdf" -
fi
