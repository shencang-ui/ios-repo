#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

if [[ $# -gt 0 ]]; then
    if [[ $# -eq 1 && $1 == --help ]]; then
        printf '用法：%s\n' "${0##*/}"
        exit 0
    fi
    printf '错误：此脚本无需参数。用法：%s\n' "${0##*/}" >&2
    exit 2
fi

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
source scripts/lib/deb.sh
require_tools dpkg-deb flock
lock_debs -s debs

shopt -s nullglob dotglob
packages=(debs/*.deb)

./scripts/make-index.sh --check
for deb in "${packages[@]}"; do
    control_field "$deb" Maintainer >/dev/null
    control_field "$deb" Description >/dev/null
    dpkg-deb --contents "$deb" >/dev/null || fail "$deb 的数据归档无法读取。"
done

printf '发布检查通过，共 %d 个 .deb。\n' "${#packages[@]}"
