# Changelog

## v2.0.0 — 2026-03-13

### Breaking / 架构
- 入口 `pttools.sh` 模块化：逻辑拆至 `lib/`、`scripts/install/`、`scripts/maintain/`、`scripts/optimize/`
- 主菜单重组为 `[QB]` / `[Docker]` / `[系统]` / `[维护]`
- 移除根目录备份脚本与重复 QB 副本（`beifen.sh`、`ptdockerbeifen.sh` 等）

### Bug 修复
- Docker Compose 下载改为扁平路径 `configs/docker-compose/<file>.yml`（修复错误子目录导致菜单 6 失败）
- Vertex Compose URL 同步修正
- `update_system` 按发行版使用 apt / yum|dnf（修复 CentOS 假成功）
- 应用目录名与 volume 路径对齐；安装时 sed 替换 `/opt/docker`、`/opt/downloads`
- 修正菜单端口与真实 yml 不一致（Filebrowser、Qiandao、Ikaros 等）
- 补齐缺失 Compose：`aria2.yml`、`flexget.yml`、`sun-panel.yml`
- 下架无对应镜像的菜单项（如 pt-nexus / skit-panel / mdcng）

### 安全
- 安装凭据支持随机强密码；日志脱敏（不写明文密码）
- 数据目录不再 `chmod 777`，改用 PUID/PGID + 775
- 原生 QB 启用 CSRF/Clickjacking 保护（4.3.9 配置）
- 删除脚本需输入 `yes`；第三方 jerry048 入口需显式确认
- Transmission 默认口令改为占位 `changeme_please`

### 功能
- QB 三档：官方 Docker / 经典本地编译 / 社区增强（jerry048）
- 接通 VPS 优化（原「开发中」菜单）
- 实现推荐栈 / 全套 Docker 一键
- 应用更新、配置备份/恢复
- `/etc/pttools/installed.list` 安装登记
- 非交互 CLI：`--install` / `--optimize` / `--update-all` / `--backup` / `--list` / `--yes`
- QB 安装后可选 PTBoost

### UI
- 来源标注、安装摘要、窄终端 Docker 菜单单列降级

### 文档
- 重写 README；统一 `GITHUB_RAW` 为 `everett7623/PTtools`

## v1.1.0 — 2025-09-19

- 初版交互安装：远程 QB 脚本、Vertex、Docker 分类菜单、卸载
