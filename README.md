# PTtools

PT / 种子箱一键安装与运维工具（Bash CLI），面向 Debian/Ubuntu 与 CentOS/RHEL VPS。

**当前版本: v2.0.0**

## 一键运行

```bash
bash <(wget -qO- https://raw.githubusercontent.com/everett7623/PTtools/main/pttools.sh)
```

或克隆后本地运行：

```bash
git clone https://github.com/everett7623/PTtools.git
cd PTtools
sudo bash pttools.sh
```

## qBittorrent 三档说明（请看清来源）

| 档位 | 菜单入口 | 实际性质 |
|------|----------|----------|
| **官方发行（Docker）** | QB → 官方 Docker | `linuxserver/qbittorrent` 镜像，跟踪上游官方发布 |
| **经典 PT 编译** | QB → 经典编译 4.3.8 / 4.3.9 | **官方源码标签** + libtorrent 1.2.x 本地编译；脚本在仓库内可审计 |
| **社区增强（第三方）** | QB → jerry048 | [Dedicated-Seedbox](https://github.com/jerry048/Dedicated-Seedbox)，可选 BBRx / autobrr 等；执行前需显式确认 |

> 原生 4.3.8/4.3.9 **不是** `apt` 官方二进制包，而是社区常用的经典编译路线。

## 主要功能

- Docker 环境安装（官方 / 阿里云镜像）
- 分类 Docker 应用目录（下载器、*arr、媒体库、PT 工具等）
- 推荐栈 / 全套一键安装
- VPS 系统优化（sysctl / BBR / swap / limits，先备份）
- 应用更新、配置备份与恢复
- 安装登记（`/etc/pttools/installed.list`）
- 非交互模式（适合自动化）

## 非交互示例

```bash
sudo bash pttools.sh --yes --install docker:emby
sudo bash pttools.sh --install qb:docker-latest
sudo bash pttools.sh --install qb:classic-438
sudo bash pttools.sh --optimize
sudo bash pttools.sh --update-all
sudo bash pttools.sh --backup
sudo bash pttools.sh --list
```

环境变量：`PTTOOLS_USER` / `PTTOOLS_PASS` / `PTTOOLS_WEB_PORT` / `PTTOOLS_BT_PORT` / `DOCKER_DIR` / `DOWNLOADS_DIR`

## 目录约定

| 路径 | 用途 |
|------|------|
| `/opt/docker` | Docker 应用数据 |
| `/opt/downloads` | 统一下载目录 |
| `/opt/logs/pttools` | 日志 |
| `/etc/pttools/config.env` | 运行时配置 |
| `/etc/pttools/installed.list` | 安装登记 |
| `/etc/pttools/backups/` | 配置备份 |

## 仓库结构

```
pttools.sh                 # 入口（瘦客户端）
lib/                       # 公共库、登记表
scripts/install/           # Docker / QB / 应用
scripts/optimize/          # VPS 优化
scripts/maintain/          # 更新、备份、卸载 UI
scripts/uninstall/         # 卸载模块
configs/ptdocker.sh        # Docker 分类菜单
configs/docker-compose/    # 扁平 Compose 模板
```

## 安全提示

- 安装时默认生成**随机强密码**（可自定义）；请当场保存，日志会脱敏。
- 不再对数据目录使用 `chmod 777`，改为按 `PUID/PGID` 赋权。
- 第三方脚本（jerry048）需输入 `yes` 明确确认后才会执行。
- 互联网暴露的 WebUI 请配合防火墙 / 反向代理 / 强密码。

## 免责声明

- 本工具仅供学习与合法自用。请遵守各 PT 站点与当地法律法规。
- 远程第三方脚本的行为与安全由对应作者负责；PTtools 仅提供可选入口并标注来源。
- MIT License，使用风险自负。

## English (short)

PTtools is a Chinese-first seedbox installer for Debian/Ubuntu/CentOS. It installs qBittorrent (Docker official images, classic source builds, or optional jerry048 third-party script), Docker media/*arr apps, VPS tuning, backup/update, and a non-interactive CLI. Run as root. See tables above for QB source meanings.

## License

MIT — see [LICENSE](LICENSE)
