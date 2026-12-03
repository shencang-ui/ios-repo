#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

usage() {
    printf '用法：%s <文件.deb>\n' "${0##*/}"
}

if [[ $# -eq 1 && $1 == --help ]]; then
    usage
    exit 0
fi
if [[ $# -ne 1 ]]; then
    usage >&2
    exit 2
fi

root=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
source "$root/scripts/lib/deb.sh"
input=$1
[[ $input == *.deb && -f "$input" ]] || fail "找不到 .deb 文件：$input"
require_tools dpkg-deb dpkg flock
lock_debs -x "$root/debs"

shopt -s nullglob dotglob
for archive in "$root"/debs/*.deb; do
    read_deb_metadata "$archive"
    record_deb "$archive"
done

pending=$(mktemp "$root/debs/.import.XXXXXX")
trap 'rm -f -- "$pending"' EXIT
cp -- "$input" "$pending" || fail "无法复制 $input。"
read_deb_metadata "$pending"
record_deb "$input"
control_field "$pending" Maintainer >/dev/null
control_field "$pending" Description >/dev/null
dpkg-deb --contents "$pending" >/dev/null || fail "$input 的数据归档无法读取。"

# 将 Debian 版本中的冒号替换为下划线，以便在 Windows 上检出。
filename="${deb_package}_${deb_version//:/_}_${deb_architecture}.deb"
target="$root/debs/$filename"
[[ ! -e "$target" && ! -L "$target" ]] || fail "目标已存在：debs/$filename"
chmod 644 "$pending"
mv -T -- "$pending" "$target"
printf '已添加 debs/%s。运行 scripts/make-index.sh 更新索引。\n' "$filename"
