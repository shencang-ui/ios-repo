# 公共函数由软件源脚本加载。

fail() {
    printf '错误：%s\n' "$*" >&2
    exit 1
}

require_tools() {
    local tool
    for tool in "$@"; do
        command -v "$tool" >/dev/null || fail "缺少 $tool，请按 README.md 配置 Debian/Ubuntu 或 WSL 环境。"
    done
}

lock_debs() {
    local mode=$1 directory=$2
    [[ -d "$directory" ]] || fail '找不到 debs/ 目录。'
    exec 9< "$directory" || fail '无法打开 debs/。'
    flock "$mode" 9 || fail '无法锁定 debs/。'
}

control_field() {
    local value
    value=$(dpkg-deb --field "$1" "$2") || fail "$1 无法读取 control 字段 $2。"
    [[ $value =~ [^[:space:]] ]] || fail "$1 缺少 control 字段 $2。"
    printf '%s\n' "$value"
}

read_deb_metadata() {
    local archive=$1
    [[ -f "$archive" && ! -L "$archive" ]] || fail "$archive 必须是普通 .deb 文件。"
    deb_package=$(control_field "$archive" Package)
    deb_version=$(control_field "$archive" Version)
    deb_architecture=$(control_field "$archive" Architecture)
    dpkg --validate-pkgname "$deb_package" || fail "$archive 的 Package 不合法：$deb_package"
    dpkg --validate-version "$deb_version" || fail "$archive 的 Version 不合法：$deb_version"
    case "$deb_architecture" in
        iphoneos-arm|iphoneos-arm64|iphoneos-arm64e|all) ;;
        *) fail "$archive 的 Architecture 不在此 Cydia/Sileo 源的支持范围内：$deb_architecture" ;;
    esac
}

declare -A versions_by_package=()
declare -A catalog_architectures=()

record_deb() {
    local archive=$1 previous
    local -a versions
    read -r -a versions <<< "${versions_by_package[$deb_package]-}"
    for previous in "${versions[@]}"; do
        if dpkg --compare-versions "$deb_version" eq "$previous"; then
            fail "重复的 Package+Version：$deb_package $deb_version（$archive，已有版本 $previous）。"
        fi
    done
    versions_by_package[$deb_package]="${versions[*]} $deb_version"
    catalog_architectures[$deb_architecture]=1
}
