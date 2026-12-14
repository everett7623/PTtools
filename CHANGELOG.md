# Changelog

## v3.0.1 — 2026-03-14

- 修正目录端口：Vaultwarden 8222（对齐 compose）、Jellyfin 8097（与 Emby 8096 区分）
- `catalog_validate` / `--validate-catalog`；`scripts/maintain/catalog_export.sh`
- 修复 `catalog_load` 重复加载时的 associative array 清理（兼容 Bash 4+）
- Dashboard 集成 `telemetry` 告警；向导导出 `profile.env`
- 远程 catalog 空索引失败提示

## v3.0.0 — 2026-03-14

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

## v2.0.0 — 2026-03-13

- 模块化入口、修复 Compose 子目录 bug、CentOS 更新、安全默认值、QB 三档、文档

## v1.1.0 — 2025-09-19

- 初版交互安装
