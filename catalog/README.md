# Catalog

声明式应用与套餐定义。本地运行优先读本目录；`curl|bash` 远程模式读 `index.tsv` / `stacks.tsv`。

## 添加应用

1. `configs/docker-compose/<id>.yml`
2. `catalog/apps/<id>.app`
3. 更新 `index.tsv`（或运行入口后由维护者导出）

## 字段

| 键 | 含义 |
|----|------|
| id | 唯一 ID |
| name | 显示名 |
| category | download / automation / media / network / system / pt |
| yml | Compose 文件名 |
| port | Web 端口或 N/A |
| deps | 逗号分隔依赖 ID |
| tags | 逗号分隔标签 |
| type | docker / native_qb_classic / native_redirect |
| dir | `/opt/docker` 下目录名 |
| desc | 一句话 |
