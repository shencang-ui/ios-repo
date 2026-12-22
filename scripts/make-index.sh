#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
umask 022

usage() {
    printf '用法：%s [--check]\n默认生成索引文件。--check 核对现有索引。\n' "${0##*/}"
}

if [[ $# -eq 0 ]]; then
    check=false
elif [[ $# -eq 1 && $1 == --check ]]; then
    check=true
elif [[ $# -eq 1 && $1 == --help ]]; then
    usage
    exit 0
else
    usage >&2
    exit 2
fi

cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
source scripts/lib/deb.sh
require_tools dpkg-deb dpkg dpkg-scanpackages apt-ftparchive gzip flock
if "$check"; then
    lock_debs -s debs
else
    lock_debs -x debs
fi

shopt -s nullglob dotglob
packages=(debs/*.deb)

# 固定扫描范围和 Filename 的相对路径，并在发布前备齐索引文件。
work=$(mktemp -d "$PWD/.index.XXXXXX")
trap 'rm -rf -- "$work"' EXIT
mkdir -- "$work/debs"
for deb in "${packages[@]}"; do
    read_deb_metadata "$deb"
    record_deb "$deb"
    ln -s -- "$PWD/$deb" "$work/$deb"
done

# 将分类表转换成只覆盖 Section 的 dpkg-scanpackages 附加覆盖文件。
[[ -f section-overrides.tsv ]] || fail '缺少 section-overrides.tsv。'
declare -A section_by_package=()
line_number=0
while IFS= read -r line || [[ -n $line ]]; do
    ((++line_number))
    [[ -n $line && $line != \#* ]] || continue
    package=${line%%$'\t'*}
    section=${line#*$'\t'}
    [[ $line == *$'\t'* && $package =~ ^[[:alnum:]][[:alnum:].+-]+$ ]] \
        || fail "section-overrides.tsv 第 $line_number 行必须以 TAB 分隔 Package 和 Section。"
    case "$section" in
        液态玻璃|系统级插件|应用级插件|微信插件|去广告|主题美化|应用与工具) ;;
        *) fail "section-overrides.tsv 第 $line_number 行的分类不受支持：$section" ;;
    esac
    [[ -z ${section_by_package[$package]+set} ]] || fail "$package 的分类重复。"
    section_by_package[$package]=$section
    printf '%s Section %s\n' "$package" "$section"
done < section-overrides.tsv > "$work/section-overrides"

(cd -- "$work" && dpkg-scanpackages --multiversion --extra-override section-overrides debs > Packages) \
    || fail '生成 Packages 失败。'
# 仅在简介首行添加前缀，保留原包的多行描述及其他字段。
awk -F '\t' '
    FILENAME == ARGV[1] {
        if (/^#/ || !length) next
        if (NF != 2 || $1 !~ /^[[:alnum:]][[:alnum:].+-]+$/ || $2 ~ /^[[:space:]]*$/ || $1 in prefix) {
            print "无效或重复的描述前缀，行号 " FNR > "/dev/stderr"
            exit 1
        }
        prefix[$1] = $2
        next
    }
    /^$/ { pkg = "" }
    /^Package: / { pkg = substr($0, 10) }
    /^Description: / && (pkg in prefix) {
        print "Description: " prefix[pkg] " " substr($0, 14)
        next
    }
    { print }
' scripts/lib/description-prefixes.tsv "$work/Packages" > "$work/prefixed"
mv -- "$work/prefixed" "$work/Packages"

# Optional Sileo native depictions are declared outside the .deb so the
# published binary remains byte-for-byte identical to the audited artifact.
depiction_overrides=depictions-overrides.tsv
if [[ -f $depiction_overrides ]]; then
    declare -A depiction_by_package=()
    line_number=0
    while IFS=$'\t' read -r package depiction_url extra || [[ -n $package ]]; do
        ((++line_number))
        [[ -z $extra && $package != \#* && -n $package ]] || continue
        [[ $package =~ ^[[:alnum:]][[:alnum:].+-]+$ && $depiction_url =~ ^https:// ]] \
            || fail "depictions-overrides.tsv line $line_number must contain Package and HTTPS URL separated by TAB"
        [[ -z ${depiction_by_package[$package]+set} ]] \
            || fail "duplicate depiction override for $package"
        depiction_by_package[$package]=$depiction_url
    done < "$depiction_overrides"
    # Populate awk's URL map from the validated TSV and inject missing fields.
    awk -F '\t' 'FNR == NR { if ($0 !~ /^#/ && NF == 2) url[$1] = $2; next }
        /^Package: / { pkg = substr($0, 10); inserted = 0 }
        /^Sileodepiction: / { inserted = 1 }
        /^$/ { if (pkg in url && !inserted) print "Sileodepiction: " url[pkg]; print; pkg = ""; next }
        { print }
        END { if (pkg in url && !inserted) print "Sileodepiction: " url[pkg] }
    ' "$depiction_overrides" "$work/Packages" > "$work/depicted"
    mv -- "$work/depicted" "$work/Packages"
fi
entries=$(awk '/^Filename: / { count++ } END { print count + 0 }' "$work/Packages")
[[ $entries -eq ${#packages[@]} ]] \
    || fail "Packages 包含 $entries 个条目，debs/ 中有 ${#packages[@]} 个 .deb。"

# 扫描器保留 control 中的大小写，dpkg-deb 单字段查询使用小写标识。
awk '/^Package: / { print $2 }' "$work/Packages" > "$work/package-ids"
while IFS= read -r package; do
    [[ -n ${section_by_package[$package]+set} ]] \
        || fail "section-overrides.tsv 缺少 $package 的分类。"
done < "$work/package-ids"

if [[ ${#packages[@]} -eq 0 ]]; then
    architectures='iphoneos-arm iphoneos-arm64 iphoneos-arm64e all'
else
    architectures=$(printf '%s\n' "${!catalog_architectures[@]}" | sort | paste -sd ' ' -)
fi
release_options=(
    -o 'APT::FTPArchive::Release::Origin=深藏自用源'
    -o 'APT::FTPArchive::Release::Label=深藏自用源'
    -o 'APT::FTPArchive::Release::Suite=stable'
    -o 'APT::FTPArchive::Release::Codename=stable'
    -o 'APT::FTPArchive::Release::Components=main'
    -o 'APT::FTPArchive::Release::Description=面向 Cydia 和 Sileo 的 iOS 软件源'
    -o "APT::FTPArchive::Release::Architectures=$architectures"
)

if "$check"; then
    for file in Packages Packages.gz Release; do
        [[ -f "$file" ]] || fail "缺少 $file，请运行 scripts/make-index.sh。"
    done
    cmp -s -- Packages "$work/Packages" || fail 'Packages 与 debs/ 或分类表不一致，请重新生成索引。'
    cp -- Packages.gz "$work/Packages.gz"
    gzip -dc -- "$work/Packages.gz" | cmp -s -- "$work/Packages" - \
        || fail 'Packages.gz 无法解压或解压内容与 Packages 不一致。'
    release_date=$(sed -n 's/^Date: //p' Release)
    [[ -n "$release_date" ]] || fail 'Release 缺少 Date 字段。'
    release_options+=(-o "APT::FTPArchive::Release::Date=$release_date")
else
    gzip -n -c -- "$work/Packages" > "$work/Packages.gz" || fail '生成 Packages.gz 失败。'
fi

(cd -- "$work" && apt-ftparchive "${release_options[@]}" release . > Release.new) \
    || fail '生成 Release 失败。'

if "$check"; then
    cmp -s -- Release "$work/Release.new" || fail 'Release 的元数据、索引大小或校验和不一致。'
    printf '索引与 debs/ 和分类表一致。\n'
else
    for file in Packages Packages.gz Release; do
        [[ ! -d "$file" ]] || fail "索引目标路径是目录：$file"
    done
    mv -f -- "$work/Packages" Packages
    mv -f -- "$work/Packages.gz" Packages.gz
    mv -f -- "$work/Release.new" Release
    printf '已生成 Packages、Packages.gz 和 Release。\n'
fi
