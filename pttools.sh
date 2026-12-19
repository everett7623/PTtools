#!/bin/bash
# ===================================================================================================
# PTtools v3 — 声明式 PT/种子箱工作台
# 作者: everettlabs (GitHub: everett7623)
# 使用: bash <(wget -qO- https://raw.githubusercontent.com/everett7623/PTtools/main/pttools.sh)
#       sudo bash pttools.sh
# ===================================================================================================

set -o pipefail

PTTOOLS_VERSION="v3.1.1"
GITHUB_RAW="${GITHUB_RAW:-https://raw.githubusercontent.com/everett7623/PTtools/main}"

_pttools_bootstrap_root() {
    local src="${BASH_SOURCE[0]:-$0}"
    if [[ "$src" == /dev/fd/* || "$src" == /proc/self/fd/* || "$src" == - ]]; then
        echo ""
        return
    fi
    local dir
    dir="$(cd "$(dirname "$src")" 2>/dev/null && pwd)"
    if [[ -n "$dir" && -f "${dir}/lib/common.sh" ]]; then
        echo "$dir"
    else
        echo ""
    fi
}

PTTOOLS_ROOT="$(_pttools_bootstrap_root)"
export PTTOOLS_ROOT GITHUB_RAW PTTOOLS_VERSION

pt_source() {
    local rel="$1"
    if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/${rel}" ]]; then
        # shellcheck disable=SC1090
        source "${PTTOOLS_ROOT}/${rel}"
        return 0
    fi
    local tmp
    tmp="$(mktemp)"
    local ok=0
    if command -v curl &>/dev/null; then
        curl -fsSL -H 'Cache-Control: no-cache' --retry 3 "${GITHUB_RAW}/${rel}" -o "$tmp" && ok=1
    elif command -v wget &>/dev/null; then
        wget --no-cache -qO "$tmp" "${GITHUB_RAW}/${rel}" && ok=1
    fi
    if [[ $ok -eq 1 && -s "$tmp" ]]; then
        # shellcheck disable=SC1090
        source "$tmp"
        rm -f "$tmp"
        return 0
    fi
    rm -f "$tmp"
    echo "无法加载模块: ${rel}（需要 curl 或 wget）" >&2
    return 1
}

# Core libs
pt_source "lib/common.sh" || exit 1
pt_source "lib/registry.sh" || exit 1
pt_source "lib/ui.sh" || exit 1
pt_source "lib/ports.sh" || exit 1
pt_source "lib/catalog.sh" || exit 1

# Install backends
pt_source "scripts/install/docker/docker_install.sh" || exit 1
pt_source "scripts/install/qb/qb_docker.sh" || exit 1
pt_source "scripts/install/qb/qb_classic.sh" || exit 1
pt_source "scripts/install/qb/qb_jerry.sh" || exit 1
pt_source "scripts/install/qb/qb_vertex.sh" || exit 1

# Maintain
pt_source "scripts/maintain/backup.sh" || exit 1
pt_source "scripts/maintain/update.sh" || exit 1
pt_source "scripts/maintain/uninstall_ui.sh" || exit 1

# Experience modules
pt_source "modules/doctor.sh" || exit 1
pt_source "modules/dashboard.sh" || exit 1
pt_source "modules/wizard.sh" || exit 1
pt_source "modules/selfupdate.sh" || exit 1
pt_source "modules/catalog_browser.sh" || exit 1
pt_source "modules/telemetry.sh" || exit 1

# Override banner
show_banner() { ui_banner_v3; }

run_system_optimize() {
    echo -e "${CYAN}系统优化${NC}"
    echo "  1) 应用优化（先备份）"
    echo "  2) 回滚"
    echo "  0) 返回"
    local c
    read -r -p "请选择: " c
    local rel="scripts/optimize/vps_optimize.sh"
    local script=""
    if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/${rel}" ]]; then
        script="${PTTOOLS_ROOT}/${rel}"
    else
        script="$(mktemp)"
        curl -fsSL "${GITHUB_RAW}/${rel}" -o "$script" || { log_error "下载失败"; return 1; }
    fi
    case "$c" in
        1) confirm_yes "将修改 sysctl/BBR/limits，确认?" && bash "$script" ;;
        2) bash "$script" revert ;;
        *) ;;
    esac
    [[ "$script" == /tmp/* ]] && rm -f "$script"
}

remove_script_copy() {
    if ! confirm_danger "输入 yes 确认删除当前脚本文件"; then return; fi
    local target="${BASH_SOURCE[0]:-$0}"
    if [[ "$target" == /dev/fd/* || "$target" == /proc/self/fd/* ]]; then
        log_warn "管道运行无本地文件可删"
        return
    fi
    [[ "$target" == *pttools.sh ]] || { log_error "拒绝删除: $target"; return; }
    rm -f "$target" && log_info "已删除 $target" && exit 0
}

show_qb_menu() {
    while true; do
        clear
        ui_box_title "QB 安装中心（来源已标注）"
        ui_menu_item "1" "官方发行（Docker / linuxserver）" "跟踪上游发布"
        ui_menu_item "2" "经典 PT 编译 4.3.8 / 4.3.9" "本地可审计脚本"
        ui_menu_item "3" "社区增强 jerry048" "第三方，需确认"
        ui_menu_item "4" "Vertex 组合"
        ui_menu_item "5" "PTBoost 刷流调优"
        ui_menu_item "0" "返回"
        local c
        read -r -p "请选择: " c
        case "$c" in
            1) show_qb_docker_menu; press_any_key ;;
            2) show_qb_classic_menu; press_any_key ;;
            3) install_qb_jerry_enhanced; press_any_key ;;
            4) show_vertex_combo_menu; press_any_key ;;
            5) run_ptboost; press_any_key ;;
            0) return ;;
        esac
    done
}

show_menu() {
    show_banner
    ui_section "体验"
    ui_menu_item "1" "控制面板 Dashboard" "容器 / 登记 / 资源"
    ui_menu_item "2" "环境体检 Doctor"
    ui_menu_item "3" "开局向导 Wizard" "配置档一键开装"
    echo
    ui_section "安装"
    ui_menu_item "4" "QB 安装中心" "官方 / 经典 / 社区"
    ui_menu_item "5" "应用目录 Catalog" "搜索 · 分类 · 套餐"
    ui_menu_item "6" "安装 Docker 环境"
    echo
    ui_section "系统"
    ui_menu_item "7" "VPS 性能优化"
    ui_menu_item "8" "端口冲突扫描"
    echo
    ui_section "维护"
    ui_menu_item "9"  "应用更新"
    ui_menu_item "10" "备份 / 恢复"
    ui_menu_item "11" "卸载"
    ui_menu_item "12" "自更新 PTtools"
    ui_menu_item "13" "删除本机脚本副本"
    ui_menu_item "0"  "退出"
    echo
}

main_menu_loop() {
    while true; do
        show_menu
        local choice
        read -r -p "请输入选项: " choice
        log_message "菜单: $choice"
        case "$choice" in
            1) dashboard_show; press_any_key ;;
            2) doctor_run; press_any_key ;;
            3) wizard_run; press_any_key ;;
            4) show_qb_menu ;;
            5) catalog_browser_menu; press_any_key ;;
            6) ensure_docker_installed; check_docker_status; press_any_key ;;
            7) run_system_optimize; press_any_key ;;
            8) catalog_load; port_scan_catalog_conflicts; press_any_key ;;
            9) show_update_menu; press_any_key ;;
            10) show_backup_menu; press_any_key ;;
            11) show_uninstall_menu; press_any_key ;;
            12) selfupdate_run; press_any_key ;;
            13) remove_script_copy ;;
            0) echo -e "${GREEN}感谢使用 PTtools！${NC}"; exit 0 ;;
            *) echo -e "${RED}无效选项${NC}"; sleep 1 ;;
        esac
    done
}

usage() {
    cat << EOF
PTtools ${PTTOOLS_VERSION}

  sudo bash pttools.sh
  sudo bash pttools.sh --doctor
  sudo bash pttools.sh --dashboard
  sudo bash pttools.sh --wizard
  sudo bash pttools.sh --yes --install docker:emby
  sudo bash pttools.sh --install qb:docker-latest
  sudo bash pttools.sh --install qb:classic-438
  sudo bash pttools.sh --install stack:seedbox-lite
  sudo bash pttools.sh --optimize
  sudo bash pttools.sh --update-all
  sudo bash pttools.sh --backup
  sudo bash pttools.sh --list
  sudo bash pttools.sh --self-update
  sudo bash pttools.sh --validate-catalog
  sudo bash scripts/maintain/catalog_export.sh

  # 危险操作（jerry / 危险卸载等）--yes 无效，需：
  #   PTTOOLS_CONFIRM_DANGER=yes sudo bash pttools.sh --install qb:jerry
EOF
}

run_cli_install() {
    local spec="$1"
    case "$spec" in
        docker:*)
            local app="${spec#docker:}"
            ensure_docker_installed || exit 1
            catalog_load || true
            if [[ -n "${CAT_NAME[$app]:-}" ]]; then
                catalog_install_app "$app"
            else
                install_compose_app "$app" "$app" "${app}.yml" "N/A"
            fi
            ;;
        stack:*)
            catalog_load || exit 1
            catalog_install_stack "${spec#stack:}"
            ;;
        qb:docker-latest) install_qb_docker latest ;;
        qb:docker-467) install_qb_docker 4.6.7 ;;
        qb:classic-438) install_qb438_classic ;;
        qb:classic-439) install_qb439_classic ;;
        qb:jerry) install_qb_jerry_enhanced ;;
        *) log_error "未知目标: $spec"; usage; exit 1 ;;
    esac
}

parse_args_and_run() {
    local do_install="" do_optimize=0 do_update=0 do_backup=0 do_list=0
    local do_doctor=0 do_dash=0 do_wizard=0 do_self=0 do_validate=0
    while [[ $# -gt 0 ]]; do
        case "$1" in
            -h|--help) usage; exit 0 ;;
            -y|--yes) PTTOOLS_ASSUME_YES=1; export PTTOOLS_ASSUME_YES ;;
            --non-interactive) PTTOOLS_NONINTERACTIVE=1; PTTOOLS_ASSUME_YES=1; export PTTOOLS_NONINTERACTIVE PTTOOLS_ASSUME_YES ;;
            --install)
                if [[ $# -lt 2 || -z "${2:-}" || "${2:-}" == -* ]]; then
                    echo "错误: --install 需要指定目标（如 docker:emby 或 stack:seedbox-lite）" >&2
                    usage
                    exit 1
                fi
                do_install="$2"
                PTTOOLS_NONINTERACTIVE=1
                PTTOOLS_ASSUME_YES=1
                export PTTOOLS_NONINTERACTIVE PTTOOLS_ASSUME_YES
                shift
                ;;
            --optimize) do_optimize=1; PTTOOLS_ASSUME_YES=1 ;;
            --update-all) do_update=1 ;;
            --backup) do_backup=1 ;;
            --list) do_list=1 ;;
            --doctor) do_doctor=1 ;;
            --dashboard) do_dash=1 ;;
            --wizard) do_wizard=1 ;;
            --self-update) do_self=1 ;;
            --validate-catalog) do_validate=1 ;;
            *) echo "未知参数: $1"; usage; exit 1 ;;
        esac
        shift
    done

    # Read-only / CI-friendly actions do not require root or distro check
    if [[ $do_validate -eq 1 && -z "$do_install" && $do_optimize -eq 0 && $do_update -eq 0 && $do_backup -eq 0 && $do_list -eq 0 && $do_doctor -eq 0 && $do_dash -eq 0 && $do_wizard -eq 0 && $do_self -eq 0 ]]; then
        if [[ $EUID -ne 0 && ! -w "$LOG_DIR" ]]; then
            LOG_DIR="/tmp/pttools-validate"
            PTTOOLS_LOG_FILE="${LOG_DIR}/pttools.log"
        fi
        catalog_validate
        exit $?
    fi

    if [[ -n "$do_install" || $do_optimize -eq 1 || $do_update -eq 1 || $do_backup -eq 1 || $do_list -eq 1 || $do_doctor -eq 1 || $do_dash -eq 1 || $do_wizard -eq 1 || $do_self -eq 1 || $do_validate -eq 1 ]]; then
        local rc=0
        # Only mutating operations enforce root & distro checks
        if [[ -n "$do_install" || $do_optimize -eq 1 || $do_update -eq 1 || $do_backup -eq 1 || $do_wizard -eq 1 || $do_self -eq 1 ]]; then
            check_root
            check_system
            ensure_config_env
            create_directories
        else
            [[ $EUID -eq 0 ]] && ensure_config_env || true
        fi

        if [[ $do_validate -eq 1 ]]; then
            catalog_validate || rc=$?
        fi
        if [[ $do_doctor -eq 1 ]]; then
            doctor_run || rc=$?
        fi
        if [[ $do_dash -eq 1 ]]; then
            dashboard_show || rc=$?
        fi
        if [[ $do_wizard -eq 1 ]]; then
            wizard_run || rc=$?
        fi
        if [[ $do_self -eq 1 ]]; then
            selfupdate_run || rc=$?
        fi
        if [[ -n "$do_install" ]]; then
            run_cli_install "$do_install" || rc=$?
        fi
        if [[ $do_optimize -eq 1 ]]; then
            local rel="scripts/optimize/vps_optimize.sh"
            if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/${rel}" ]]; then
                bash "${PTTOOLS_ROOT}/${rel}" || rc=$?
            else
                bash <(curl -fsSL "${GITHUB_RAW}/${rel}") || rc=$?
            fi
        fi
        if [[ $do_update -eq 1 ]]; then
            update_all_docker_apps || rc=$?
        fi
        if [[ $do_backup -eq 1 ]]; then
            backup_pttools || rc=$?
        fi
        if [[ $do_list -eq 1 ]]; then
            registry_list || rc=$?
        fi
        exit "$rc"
    fi
}

parse_args_and_run "$@"

clear
ui_banner_v3
echo -e "${YELLOW}初始化 PTtools ${PTTOOLS_VERSION}...${NC}"
check_root
check_system
update_system
install_base_tools || exit 1
ensure_config_env
create_directories
save_config_env
check_docker_status
# Preload catalog (best-effort)
catalog_load || log_warn "目录稍后在菜单中再加载"

if wizard_needed && [[ "$PTTOOLS_NONINTERACTIVE" != "1" ]]; then
    echo
    if confirm_yes "检测到首次运行，是否进入开局向导?"; then
        wizard_run
    else
        wizard_mark_done
    fi
fi

log_info "就绪"
main_menu_loop
