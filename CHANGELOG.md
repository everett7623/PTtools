# Changelog

## v3.1.1 — 2026-12-19

- 修复更新后版本号跳回旧版本的问题：`ensure_config_env()` 不再用旧 `/etc/pttools/config.env` 里的 `PTTOOLS_VERSION` 覆盖当前运行脚本版本
- 修复 `selfupdate_run` 更新完成后未重载新进程的问题（git 模式自动 `exec` 重载、管道模式自动拉取最新版本并绕过 GitHub Raw 缓存）
- 修复状态栏在 `installed.list` 为空时 `grep -c` 多输出一行 `0` 的显示异常
- `_pttools_bootstrap_root` 校验 `lib/common.sh` 存在性，避免独立单文件脚本误判仓库根目录；CI 补充版本保活与状态栏单行回归测试

## v3.1.0 — 2026-12-19

### 目录扩充（68 → 86 个应用，镜像全部实时核验、零端口冲突）
- **PT 专区（`pt` +9）**：新增 `PT-Nexus (PTN)`（5274）、`Stash`（9998）、`Amane`（8005）、`MDC-NG`（9208）、`PT-Tools`（8086）、`PTBrush`（8098）、`AutoSymlink`（8094）、`Symedia`（8093）、`EmbyKeeper`
- **PT / 自动化（`automation` +3）**：新增 `qbit_manage`、`Autoremove-Torrents`、`Recyclarr`
- **下载客户端（`download` +1）**：新增 `Qui`（7476，多实例 qBittorrent 现代 WebUI）
- **媒体服务器（`media` +2）**：新增 `Seerr (Jellyseerr)`（5055）、`TinyMediaManager`（4000）
- **网络与文件（`network` +3）**：新增 `FlareSolverr`（8191）、`Byparr`（8192）、`OpenList`（5245）

## v3.0.2 — 2026-12-19

### 关键修复
- 修复 `patch_compose_paths()` 正则覆盖多卷与跨应用挂载路径的问题，保留子目录卷、含空格路径，并同步替换 `UID/GID/TZ` 与自动创建单文件卷（如 `filebrowser`）
- 61 个 Compose 模板共享网络 `pttools` 改为 `external: true`，安装前自动创建共享网络，解决多应用部署网络标签冲突；移除弃用 `version: '3.8'` 顶层键
- 修复 `lib/catalog.sh` 在 `pt_source()` 函数内 `source` 时未用 `declare -gA/-ga` 导致的关联数组作用域 Bug，并用纯 Bash 去空格提升加载速度
- 核验并替换 11 个失效或错配 Docker 镜像（`allinone`、`byte-muse`、`cloudsaver`、`dockercopilot`、`harvest`、`memos`、`metatube`、`music-tag`、`musictab`、`reseedpuppy`、`webmin`）
- 对齐 8 处 Catalog 与 Compose 端口差异并消除 `nastools` / `sun-panel` 3002 端口冲突；`catalog_validate` 增加 `.app` 与 `.yml` 端口交叉校验及碰撞检测

### 安全与稳定性
- 消除 `qb_jerry.sh` 中的 `eval` 命令注入风险，改为临时脚本 + 数组传参
- 加固 `qb438_local.sh`（自动探测多架构/多发行版 Boost 路径、API 改密安全转义）与 `qb439_local.sh`（WebUI API 自动应用随机密码、自定义端口放行、幂等 drop-in 优化、非交互不阻塞、默认关闭 DHT/PeX/LSD）
- 修复 `ptboost.sh` 覆写配置重置密码/端口/路径问题，改为保留原凭据与端口、默认关闭 DHT/PeX/LSD、保持 CSRF/Clickjacking 防护并移除每小时重启 cron
- `vaultwarden.yml` 默认关闭公开注册（`SIGNUPS_ALLOWED=false`）并注入随机 `ADMIN_TOKEN`
- 修复 `vps_optimize.sh` / `uninstall.sh` 行尾 CRLF、新增 `.gitattributes` 锁定 LF 并将全部 `.sh` 设为可执行（`100755`）；卸载脚本全面接入 `confirm_danger` 并修复包装脚本传参
- `pttools.sh` 支持 `wget` 回退、校验 `--install` 参数，并允许 `--validate-catalog`/`--doctor`/`--list` 非 root 运行
- 新增 GitHub Actions CI（`.github/workflows/ci.yml`）自动校验 LF、`bash -n`、`shellcheck`、目录与 YAML 完整性

## v3.0.1 — 2026-12-15

- 作者署名统一为 everettlabs
- 危险确认不再被 `--yes` 跳过；非交互需 `PTTOOLS_CONFIRM_DANGER=yes`
- Catalog 补齐 21 个原孤儿 Compose；Komga 端口对齐 25600；Docker Copilot / LibreSpeed 错开端口
- `catalog_validate` 增加孤儿 compose 告警
- 删除遗留 `qb438_vt.sh` / `qb439_vt.sh` / `applications/vertex.sh`
- Compose 统一 `__PUID__` / `__PGID__`；安装时注入 `__PT_PASS__` / `__PT_RPC_SECRET__` / DB 占位随机凭据
- 修正目录端口：Vaultwarden 8222、Jellyfin 8097
- `catalog_validate` / `--validate-catalog`；`scripts/maintain/catalog_export.sh`
- 修复 `catalog_load` 重复加载时的 associative array 清理（兼容 Bash 4+）
- Dashboard 集成 `telemetry` 告警；向导导出 `profile.env`
- 远程 catalog 空索引失败提示

## v3.0.0 — 2026-12-14

### 深度重构
- **声明式 Catalog**：`catalog/apps/*.app` + `catalog/stacks/*.stack`，远程用 `index.tsv`
- **模块化体验层**：Doctor / Dashboard / Wizard / Self-update / Catalog Browser
- **UI**：ASCII 标识、状态条（Docker/磁盘/负载/登记数）、分区菜单
- **端口引擎**：安装前冲突检测与全目录扫描
- **依赖提示**：`.app` 中 `deps=` 在安装时提醒
- **首次向导**：轻量刷流 / 完整影音 / Arr / 仅环境 / 经典编译
- 旧 `ptdocker.sh` 变为兼容 shim，转发到 Catalog Browser
- CLI 新增 `--doctor` `--dashboard` `--wizard` `--self-update` `--install stack:...`

### 保留自 v2
- QB 三档、模块化 install/maintain、备份更新、安全默认值、扁平 Compose URL

## v2.0.0 — 2026-12-14

- 模块化入口、修复 Compose 子目录 bug、CentOS 更新、安全默认值、QB 三档、文档

## v1.1.0 — 2025-09-19

- 初版交互安装
