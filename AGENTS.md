# Cydia / Sileo 软件源（深藏自用源）

本仓库维护 Cydia 和 Sileo 使用的 APT 扁平源。将成品 `.deb` 和对应的索引放在静态站点的同一发布根下。

发布地址：<https://shencang-ui.github.io/ios-repo/>

## 文件布局

| 路径 | 用途 |
| --- | --- |
| `debs/` | 第一层存放成品 `.deb`，随发布快照提交 |
| `Packages`、`Packages.gz` | 包元数据、相对下载路径、大小和校验和 |
| `Release` | 源元数据，以及两个索引文件的大小和校验和 |
| `section-overrides.tsv` | 按 `Package` 维护的中文分类表 |
| `CydiaIcon.png` | 源图标，512×512 PNG |
| `sileo-featured.json` | Sileo 精选列表，初始值为 `[]` |
| `icons/` | 精选条目等页面内容使用的图标 |

## 导入与版本

在 Debian/Ubuntu 或 WSL 的 Bash 环境中运行脚本。安装 `dpkg`、`dpkg-dev`、`apt-utils`、`gzip` 和 `util-linux`。

```bash
./scripts/add-deb.sh "/path/to/package.deb"
./scripts/make-index.sh
./scripts/release-check.sh
```

导入脚本从成品包读取 `Package`、`Version` 和 `Architecture`，校验后保存为 `debs/<Package>_<Version>_<Architecture>.deb`。文件名里的版本冒号替换为下划线，包内元数据保留原值。版本按 Debian 语法校验，允许 epoch、预发布后缀和打包修订号。同一 `Package` 的等价版本按 `dpkg --compare-versions` 判断，跨架构也会拒绝重复导入。更新已发布包时使用更高的 Debian 版本号。参见 [dpkg 手册](https://manpages.debian.org/stable/dpkg/dpkg.1.en.html)。

源接收 `iphoneos-arm`、`iphoneos-arm64`、`iphoneos-arm64e` 和 `all`。有包时，根据 `debs/` 中实际出现的架构填写 `Release` 的 `Architectures`。包架构应对应目标环境。

## 索引与发布

空源是合法状态，0 个包时也会生成空索引，`Release` 会列出源支持的全部架构。

在 `section-overrides.tsv` 中，每行用 TAB 分隔包内的 `Package` 和中文分类。同一标识的所有版本共享一条记录，包标识使用 `dpkg-deb -f <文件.deb>` 完整输出中的原始大小写。分类为系统级插件、应用级插件、微信插件、去广告、主题美化、应用与工具。微信专用包归微信插件，其他以广告清理为主的包归去广告。根据包的说明、注入范围和文件结构判断主要用途。构建索引时只覆盖 `Section`，校验会拒绝未分类或重复分类的包。

`scripts/make-index.sh` 用 `dpkg-scanpackages --multiversion` 从 `debs/` 生成 `Packages`，保留目录中的各个包版本。随后用 `gzip -n` 生成 `Packages.gz`，用 `apt-ftparchive release` 生成 `Release`。源元数据包含 `Components: main` 和 `Description`。使用 `scripts/make-index.sh --check` 可重新计算并核对现有索引。参见 [dpkg-scanpackages 手册](https://manpages.debian.org/stable/dpkg-dev/dpkg-scanpackages.1.en.html)和 [apt-ftparchive 手册](https://manpages.debian.org/stable/apt-utils/apt-ftparchive.1.en.html)。

`scripts/release-check.sh` 核对包元数据、架构、版本、重复项和数据归档可读性，同时检查 `Packages`、`Packages.gz` 和 `Release` 的一致性。生成与校验请使用同一工具环境。从 `debs/` 增删或替换文件后重新生成索引，提交成品包和同期索引。部署时保持根目录索引和 `debs/` 的相对路径一致，Cydia 和 Sileo 添加的源地址指向该发布根。

需要发布快照时，为对应提交加上 Git 标签，并可在 GitHub Release 上附上本批 `.deb` 和 SHA-256。参见 [GitHub Release 流程](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository)。

## 发布前检查

- [ ] 成品包、包版本和目标架构与本次发布范围一致。
- [ ] `scripts/make-index.sh` 和 `scripts/release-check.sh` 均成功。
- [ ] 按 `Packages` 中的 `Filename` 从发布站点下载，校验与 `SHA256` 一致。
- [ ] 在目标客户端刷新源，核对包列表与安装结果，检查精选项引用的图标地址。
