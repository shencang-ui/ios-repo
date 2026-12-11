# 深藏自用源

面向 Cydia 和 Sileo 的 APT 扁平软件源。`debs/` 存放成品包，根目录的 `Packages`、`Packages.gz` 和 `Release` 由包生成。`sileo-featured.json` 存放 Sileo 精选列表，`icons/` 存放图标。空源是合法状态，0 个包时也会生成空索引。

源地址：<https://shencang-ui.github.io/ios-repo/>

## 使用方法

在 Debian/Ubuntu 或 WSL 中准备工具：

```bash
sudo apt install dpkg dpkg-dev apt-utils gzip util-linux
```

从仓库根目录运行下列命令。

| 命令 | 用途 |
| --- | --- |
| `./scripts/add-deb.sh <文件.deb>` | 校验并导入成品包，拒绝重复的 `Package + Version` |
| `./scripts/make-index.sh` | 根据 `debs/` 生成三个索引文件 |
| `./scripts/make-index.sh --check` | 核对现有索引 |
| `./scripts/release-check.sh` | 校验包元数据、版本、架构、归档和索引 |

首次导入某个 `Package` 时，在 [section-overrides.tsv](section-overrides.tsv) 添加一行，以 TAB 分隔包标识和中文分类。同一包的各版本共享分类，软件源只覆盖索引中的 `Section`。

提交本批成品包和对应索引，将它们部署到同一静态站点目录。客户端添加该目录的 HTTPS 地址。详细工程约定见 [AGENTS.md](AGENTS.md)。
