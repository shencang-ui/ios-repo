#!/usr/bin/env bash
# 在独立目录生成站点，不改写电脑端已提交的索引。
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
[[ ! -e _site && ! -L _site ]] || { echo '已有 _site，请使用干净工作区。' >&2; exit 1; }
work=$(mktemp -d ./.index.XXXXXX)
: "${work:?}"
trap 'rm -rf -- "${work:?}"' EXIT
mkdir "$work/debs" "$work/scripts"
cp -R scripts/lib "$work/scripts/"
cp scripts/{make-index,release-check}.sh "$work/scripts/"
cp section-overrides.tsv "$work/"
shopt -s nullglob dotglob
for package in debs/*.deb; do
    [[ -f $package && ! -L $package ]] || { echo "非法包路径：$package" >&2; exit 1; }
    ln -- "$package" "$work/$package"
done
if ! bash "$work/scripts/make-index.sh"; then
    echo '::error::生成索引失败。新包须先在 section-overrides.tsv 按原始包标识指定中文分类。' >&2
    exit 1
fi
if ! bash "$work/scripts/release-check.sh"; then
    echo '::error::索引或归档校验失败，停止部署。' >&2
    exit 1
fi
mkdir "$work/site"
mv "$work"/{Packages,Packages.gz,Release,debs} "$work/site/"
cp index.html CydiaIcon.png sileo-featured.json "$work/site/"
for dir in assets banners icons depictions; do
    if [[ -d $dir ]]; then cp -RP "$dir" "$work/site/"; fi
done
if [[ -n $(find "$work/site" -type l -print -quit) ]]; then
    echo '::error::站点不允许符号链接。' >&2
    exit 1
fi
mv "$work/site" _site
