#!/bin/bash
# ===================================================================================================
# PTtools - PT 工具一键安装脚本
# 版本: v2.0.0
# 作者: Jensfrank (GitHub: everett7623)
# 使用: bash <(wget -qO- https://raw.githubusercontent.com/everett7623/PTtools/main/pttools.sh)
#       或在仓库根目录: sudo bash pttools.sh
# ===================================================================================================

set -o pipefail

PTTOOLS_VERSION="v2.0.0"
GITHUB_RAW="${GITHUB_RAW:-https://raw.githubusercontent.com/everett7623/PTtools/main}"

# Locate repo root when running from a clone; empty when piped from curl
_pttools_bootstrap_root() {
    local src="${BASH_SOURCE[0]:-$0}"
    if [[ "$src" == /dev/fd/* || "$src" == /proc/self/fd/* || "$src" == - ]]; then
        echo ""
        return
    fi
    cd "$(dirname "$src")" && pwd
}

PTTOOLS_ROOT="$(_pttools_bootstrap_root)"
export PTTOOLS_ROOT GITHUB_RAW PTTOOLS_VERSION

# Source helper: local file or download from GitHub raw
pt_source() {
    local rel="$1"
    if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/${rel}" ]]; then
        # shellcheck disable=SC1090
        source "${PTTOOLS_ROOT}/${rel}"
        return 0
    fi
    local tmp
    tmp="$(mktemp)"
    if curl -fsSL --retry 3 "${GITHUB_RAW}/${rel}" -o "$tmp"; then
        # shellcheck disable=SC1090
        source "$tmp"
        rm -f "$tmp"
        return 0
    fi
    rm -f "$tmp"
    echo "无法加载模块: ${rel}" >&2
    return 1
}

pt_source "lib/common.sh" || exit 1
pt_source "lib/registry.sh" || exit 1
pt_source "scripts/install/docker/docker_install.sh" || exit 1
pt_source "scripts/install/qb/qb_docker.sh" || exit 1
pt_source "scripts/install/qb/qb_classic.sh" || exit 1
pt_source "scripts/install/qb/qb_jerry.sh" || exit 1
pt_source "scripts/install/qb/qb_vertex.sh" || exit 1
pt_source "scripts/maintain/backup.sh" || exit 1
pt_source "scripts/maintain/update.sh" || exit 1
pt_source "scripts/maintain/uninstall_ui.sh" || exit 1

# ---------------- Docker apps (menu 6) ----------------
pt_docker_apps() {
    ensure_docker_installed || { press_any_key; return 1; }
    local script_rel="configs/ptdocker.sh"
    if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/${script_rel}" ]]; then
        # shellcheck disable=SC1090
        bash "${PTTOOLS_ROOT}/${script_rel}" "$DOCKER_DIR" "$DOWNLOADS_DIR" "$LOG_DIR" "$GITHUB_RAW"
        return $?
    fi
    local tmp
    tmp="$(mktemp)"
    local ptdocker_url="${GITHUB_RAW}/${script_rel}"
    log_step "下载 ptdocker.sh: $ptdocker_url"
    if ! curl -fsSL --retry 3 --retry-delay 2 "$ptdocker_url" -o "$tmp"; then
        log_error "下载 ptdocker 失败"
        rm -f "$tmp"
        press_any_key
        return 1
    fi
    bash "$tmp" "$DOCKER_DIR" "$DOWNLOADS_DIR" "$LOG_DIR" "$GITHUB_RAW"
    local rc=$?
    rm -f "$tmp"
    return $rc
}

# ---------------- Full suite (menu was 5) ----------------
install_full_docker_suite() {
    echo -e "${CYAN}全套 / 推荐 Docker 栈${NC}"
    echo "将打开套餐选择（与 Docker 菜单 88 相同逻辑）"
    if ! confirm_yes "继续?"; then return; fi
    ensure_docker_installed || return 1
    # Reuse ptdocker popular stack by invoking a tiny wrapper
    if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/configs/ptdocker.sh" ]]; then
        # Call install_popular_stack via sourcing maps — simplest: run ptdocker and tell user pick 88
        echo -e "${YELLOW}进入 Docker 菜单后输入 88 选择套餐，或直接安装下列预设:${NC}"
    fi
    echo "  1) 下载管理栈"
    echo "  2) 媒体栈"
    echo "  3) 自动化栈"
    echo "  4) 完整 PT 栈"
    echo "  5) 热门推荐"
    echo "  0) 返回"
    local c
    read -r -p "请选择: " c
    local ids=()
    case "$c" in
        1) ids=(qbittorrent transmission aria2 vertex);;
        2) ids=(emby jellyfin navidrome);;
        3) ids=(moviepilot iyuuplus sonarr radarr);;
        4) ids=(qbittorrent transmission emby moviepilot iyuuplus sonarr radarr vertex autobrr homepage watchtower netdata);;
        5) ids=(qbittorrent-latest moviepilot iyuuplus emby homepage watchtower filebrowser metatube);;
        *) return ;;
    esac
    # Map dir -> yml
    declare -A YML_MAP=(
        [qbittorrent]=qbittorrent-4.6.7.yml
        [qbittorrent-latest]=qbittorrent-latest.yml
        [transmission]=transmission.yml
        [aria2]=aria2.yml
        [vertex]=vertex.yml
        [emby]=emby.yml
        [jellyfin]=jellyfin.yml
        [navidrome]=navidrome.yml
        [moviepilot]=moviepilot.yml
        [iyuuplus]=iyuuplus.yml
        [sonarr]=sonarr.yml
        [radarr]=radarr.yml
        [autobrr]=autobrr.yml
        [homepage]=homepage.yml
        [watchtower]=watchtower.yml
        [netdata]=netdata.yml
        [filebrowser]=filebrowser.yml
        [metatube]=metatube.yml
    )
    declare -A PORT_MAP=(
        [qbittorrent]=8080 [qbittorrent-latest]=8090 [transmission]=9091 [aria2]=6800
        [vertex]=3333 [emby]=8096 [jellyfin]=8096 [navidrome]=4533
        [moviepilot]=3000 [iyuuplus]=8780 [sonarr]=8989 [radarr]=7878
        [autobrr]=7337 [homepage]=3001 [watchtower]=N/A [netdata]=19999
        [filebrowser]=8082 [metatube]=8001
    )
    local app
    for app in "${ids[@]}"; do
        install_compose_app "$app" "$app" "${YML_MAP[$app]}" "${PORT_MAP[$app]}"
    done
}

# ---------------- System optimize ----------------
run_system_optimize() {
    echo -e "${CYAN}系统优化（VPS / PT 流量）${NC}"
    echo "  1) 应用优化（先备份 sysctl）"
    echo "  2) 回滚优化"
    echo "  0) 返回"
    local c
    read -r -p "请选择: " c
    local rel="scripts/optimize/vps_optimize.sh"
    local script=""
    if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/${rel}" ]]; then
        script="${PTTOOLS_ROOT}/${rel}"
    else
        script="$(mktemp)"
        curl -fsSL "${GITHUB_RAW}/${rel}" -o "$script" || { log_error "下载优化脚本失败"; return 1; }
    fi
    case "$c" in
        1)
            confirm_yes "将修改 sysctl/BBR/limits，确认?" || return
            bash "$script"
            ;;
        2)
            bash "$script" revert
            ;;
        *) return ;;
    esac
    [[ "$script" == /tmp/* ]] && rm -f "$script"
}

# ---------------- Remove this script copy ----------------
remove_script_copy() {
    echo -e "${RED}删除本机脚本副本${NC}"
    if ! confirm_danger "输入 yes 确认删除当前脚本文件"; then
        return
    fi
    local target="${BASH_SOURCE[0]:-$0}"
    if [[ "$target" == /dev/fd/* || "$target" == /proc/self/fd/* ]]; then
        log_warn "通过管道运行，无本地文件可删。若需清理仓库请手动 rm。"
        return
    fi
    # Only delete if under known paths or explicitly confirmed path
    if [[ "$target" == *pttools.sh ]]; then
        rm -f "$target" && log_info "已删除 $target" || log_error "删除失败"
        exit 0
    fi
    log_error "拒绝删除非预期路径: $target"
}

# ---------------- QB submenu ----------------
show_qb_menu() {
    while true; do
        clear
        show_banner
        echo -e "${WHITE}[QB] qBittorrent 安装（来源已标注）${NC}"
        echo -e "${CYAN}--------------------------------------------------${NC}"
        echo -e "  1) 官方发行（Docker / linuxserver）"
        echo -e "  2) 经典 PT 编译 4.3.8 / 4.3.9（本地可审计脚本）"
        echo -e "  3) 社区增强一键（第三方 jerry048 Dedicated-Seedbox）"
        echo -e "  4) Vertex 组合安装"
        echo -e "  5) PTBoost 刷流调优（需已装原生 QB）"
        echo -e "  0) 返回主菜单"
        echo -e "${CYAN}--------------------------------------------------${NC}"
        local c
        read -r -p "请选择: " c
        case "$c" in
            1) show_qb_docker_menu; press_any_key ;;
            2) show_qb_classic_menu; press_any_key ;;
            3) install_qb_jerry_enhanced; press_any_key ;;
            4) show_vertex_combo_menu; press_any_key ;;
            5) run_ptboost; press_any_key ;;
            0) return ;;
            *) echo -e "${RED}无效选项${NC}"; sleep 1 ;;
        esac
    done
}

# ---------------- Main menu ----------------
show_menu() {
    clear
    show_banner
    echo -e "${WHITE}  [QB]${NC}"
    echo -e "${WHITE}  1. qBittorrent 安装中心（官方 Docker / 经典编译 / 社区增强）${NC}"
    echo
    echo -e "${WHITE}  [Docker]${NC}"
    echo -e "${WHITE}  2. 推荐栈 / 全套 Docker 应用一键${NC}"
    echo -e "${WHITE}  3. PT Docker 应用（分类多选）${NC}"
    echo
    echo -e "${WHITE}  [系统]${NC}"
    echo -e "${WHITE}  4. 系统优化（VPS 性能调优）${NC}"
    echo -e "${WHITE}  5. 安装 / 检查 Docker 环境${NC}"
    echo
    echo -e "${WHITE}  [维护]${NC}"
    echo -e "${WHITE}  6. 应用更新${NC}"
    echo -e "${WHITE}  7. 备份 / 恢复${NC}"
    echo -e "${WHITE}  8. 卸载应用${NC}"
    echo -e "${WHITE}  9. 查看安装登记${NC}"
    echo -e "${WHITE} 10. 删除本机脚本副本${NC}"
    echo -e "${WHITE}  0. 退出${NC}"
    echo
    echo -e "${BLUE}--------------------------------------------------${NC}"
    echo -e "${BLUE} Docker目录: ${DOCKER_DIR}  下载目录: ${DOWNLOADS_DIR}${NC}"
    echo -e "${BLUE} 日志: ${LOG_DIR}  配置: ${PTTOOLS_CONFIG}${NC}"
    echo -e "${BLUE}--------------------------------------------------${NC}"
    echo
}

main_menu_loop() {
    while true; do
        show_menu
        local choice
        read -r -p "请输入选项: " choice
        log_message "菜单选择: $choice"
        case "$choice" in
            1) show_qb_menu ;;
            2) install_full_docker_suite; press_any_key ;;
            3) pt_docker_apps; press_any_key ;;
            4) run_system_optimize; press_any_key ;;
            5) ensure_docker_installed; check_docker_status; press_any_key ;;
            6) show_update_menu; press_any_key ;;
            7) show_backup_menu; press_any_key ;;
            8) show_uninstall_menu; press_any_key ;;
            9) registry_list; press_any_key ;;
            10) remove_script_copy ;;
            0)
                echo -e "${GREEN}感谢使用 PTtools！${NC}"
                exit 0
                ;;
            *)
                echo -e "${RED}无效选项${NC}"
                sleep 1
                ;;
        esac
    done
}

# ---------------- Non-interactive CLI ----------------
usage() {
    cat << EOF
PTtools ${PTTOOLS_VERSION}

用法:
  sudo bash pttools.sh                 # 交互菜单
  sudo bash pttools.sh --yes --install docker:emby
  sudo bash pttools.sh --install qb:docker-latest
  sudo bash pttools.sh --install qb:classic-438
  sudo bash pttools.sh --install qb:classic-439
  sudo bash pttools.sh --optimize
  sudo bash pttools.sh --update-all
  sudo bash pttools.sh --backup
  sudo bash pttools.sh --list

环境变量:
  PTTOOLS_USER / PTTOOLS_PASS / PTTOOLS_WEB_PORT / PTTOOLS_BT_PORT
  DOCKER_DIR / DOWNLOADS_DIR / GITHUB_RAW
EOF
}

run_cli_install() {
    local spec="$1"
    case "$spec" in
        docker:*)
            local app="${spec#docker:}"
            ensure_docker_installed || exit 1
            install_compose_app "$app" "$app" "${app}.yml" "N/A"
            ;;
        qb:docker-latest) install_qb_docker latest ;;
        qb:docker-467) install_qb_docker 4.6.7 ;;
        qb:classic-438) install_qb438_classic ;;
        qb:classic-439) install_qb439_classic ;;
        qb:jerry) install_qb_jerry_enhanced ;;
        *)
            log_error "未知安装目标: $spec"
            usage
            exit 1
            ;;
    esac
}

parse_args_and_run() {
    local do_install="" do_optimize=0 do_update=0 do_backup=0 do_list=0
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help) usage; exit 0 ;;
            -y|--yes) PTTOOLS_ASSUME_YES=1; export PTTOOLS_ASSUME_YES ;;
            --non-interactive) PTTOOLS_NONINTERACTIVE=1; PTTOOLS_ASSUME_YES=1; export PTTOOLS_NONINTERACTIVE PTTOOLS_ASSUME_YES ;;
            --install) do_install="$2"; PTTOOLS_NONINTERACTIVE=1; PTTOOLS_ASSUME_YES=1; export PTTOOLS_NONINTERACTIVE PTTOOLS_ASSUME_YES; shift ;;
            --optimize) do_optimize=1; PTTOOLS_ASSUME_YES=1 ;;
            --update-all) do_update=1 ;;
            --backup) do_backup=1 ;;
            --list) do_list=1 ;;
            *) echo "未知参数: $1"; usage; exit 1 ;;
        esac
        shift
    done

    if [[ -n "$do_install" || $do_optimize -eq 1 || $do_update -eq 1 || $do_backup -eq 1 || $do_list -eq 1 ]]; then
        check_root
        check_system
        ensure_config_env
        create_directories
        [[ -n "$do_install" ]] && run_cli_install "$do_install"
        if [[ $do_optimize -eq 1 ]]; then
            local rel="scripts/optimize/vps_optimize.sh"
            if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/${rel}" ]]; then
                bash "${PTTOOLS_ROOT}/${rel}"
            else
                bash <(curl -fsSL "${GITHUB_RAW}/${rel}")
            fi
        fi
        [[ $do_update -eq 1 ]] && update_all_docker_apps
        [[ $do_backup -eq 1 ]] && backup_pttools
        [[ $do_list -eq 1 ]] && registry_list
        exit 0
    fi
}

# ---------------- Boot ----------------
parse_args_and_run "$@"

clear
show_banner
echo -e "${YELLOW}正在初始化 PTtools ${PTTOOLS_VERSION}...${NC}"
check_root
check_system
update_system
if ! install_base_tools; then
    log_error "基础工具安装失败"
    exit 1
fi
ensure_config_env
create_directories
save_config_env
check_docker_status
log_info "环境初始化完成"
main_menu_loop
