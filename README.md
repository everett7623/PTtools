# PTtools

声明式 PT / 种子箱工作台（Bash CLI）。面向 Debian/Ubuntu 与 CentOS/RHEL。

**版本: v3.0.1** · 作者: everettlabs

```
  ____ _____ _              _
 |  _ \_   _| |_ ___   ___ | |___
 | |_) || | | __/ _ \ / _ \| / __|
 |  __/ | | | || (_) | (_) | \__ \
 |_|    |_|  \__\___/ \___/|_|___/
```

## 一键运行

```bash
bash <(wget -qO- https://raw.githubusercontent.com/everett7623/PTtools/main/pttools.sh)
```

本地：

```bash
git clone https://github.com/everett7623/PTtools.git
cd PTtools && sudo bash pttools.sh
```

## v3 亮点

| 能力 | 说明 |
|------|------|
| **Catalog** | `catalog/apps/*.app` 声明式应用元数据；分类 / 搜索 / 标签 / 套餐 |
| **Doctor** | 权限、Docker、网络、磁盘、目录健康分 |
| **Dashboard** | 容器、登记表、原生 QB、资源一屏总览 |
| **Wizard** | 首次开局：轻量刷流 / 完整影音 / Arr / 仅环境 / 经典编译 |
| **Ports** | 安装前端口冲突扫描 |
| **Self-update** | git pull 或提示重新一键拉取 |
| **QB 三档** | 官方 Docker · 经典可审计编译 · jerry048（显式确认） |

## QB 来源说明

| 档位 | 性质 |
|------|------|
| 官方发行（Docker） | `linuxserver/qbittorrent` |
| 经典 PT 编译 | 官方源码标签 + libtorrent 1.2.x，仓库内脚本可审计 |
| 社区增强 | [jerry048/Dedicated-Seedbox](https://github.com/jerry048/Dedicated-Seedbox) 第三方 |

## 非交互 CLI

```bash
sudo bash pttools.sh --doctor
sudo bash pttools.sh --dashboard
sudo bash pttools.sh --wizard
sudo bash pttools.sh --yes --install docker:emby
sudo bash pttools.sh --install stack:seedbox-lite
sudo bash pttools.sh --install qb:classic-438
sudo bash pttools.sh --install qb:classic-439
sudo bash pttools.sh --install qb:docker-latest
sudo bash pttools.sh --install qb:docker-467
sudo bash pttools.sh --optimize
sudo bash pttools.sh --update-all
sudo bash pttools.sh --backup
sudo bash pttools.sh --list
sudo bash pttools.sh --self-update
sudo bash pttools.sh --validate-catalog
sudo bash scripts/maintain/catalog_export.sh   # 维护者：重导 index.tsv

# 危险操作（第三方 jerry / 危险卸载等）--yes 不能跳过：
PTTOOLS_CONFIRM_DANGER=yes sudo bash pttools.sh --install qb:jerry
```

向导会将所选方案写入 `/etc/pttools/profile.env`。Dashboard 会显示磁盘/内存/Docker 简要告警。

## 目录结构

```
pttools.sh                 # v3 入口
lib/                       # common / catalog / ports / ui / registry
modules/                   # doctor dashboard wizard selfupdate catalog_browser
catalog/apps/*.app         # 声明式应用
catalog/stacks/*.stack     # 套餐
catalog/index.tsv          # 远程加载索引
configs/docker-compose/    # Compose 模板（扁平）
scripts/install|maintain|optimize|uninstall/
```

### 新增一个 Docker 应用

1. 放 Compose：`configs/docker-compose/myapp.yml`（`PUID=__PUID__`，敏感项用 `__PT_PASS__` 等）
2. 写元数据：`catalog/apps/myapp.app`
3. （可选）加入某个 `catalog/stacks/*.stack`
4. 重新导出索引，或本地运行时会直接读 `.app`

`.app` 示例：

```
id=myapp
name=My App
category=automation
yml=myapp.yml
port=8080
deps=prowlarr
tags=popular
type=docker
dir=myapp
desc=一句话说明
```

## 路径约定

| 路径 | 用途 |
|------|------|
| `/opt/docker` | 应用数据 |
| `/opt/downloads` | 下载 |
| `/opt/logs/pttools` | 日志 |
| `/etc/pttools/` | config.env · installed.list · backups · wizard.state |

## 安全

- 安装时注入随机凭据（`__PT_PASS__` / `__PT_RPC_SECRET__` / DB 占位）；日志脱敏
- Compose 使用 `__PUID__` / `__PGID__`，安装时替换；数据目录 775（不再 777）
- 第三方脚本与危险卸载需输入 `yes`；**`--yes` 不能跳过**（非交互设 `PTTOOLS_CONFIRM_DANGER=yes`）

## License

MIT — 见 [LICENSE](LICENSE)。作者 everettlabs。请遵守站点规则与当地法律。
