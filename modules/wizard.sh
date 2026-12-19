#!/bin/bash
# First-run / profile wizard

wizard_mark_done() {
    mkdir -p "$PTTOOLS_ETC"
    echo "wizard_completed=$(date -Iseconds)" >> "${PTTOOLS_ETC}/wizard.state"
}

wizard_save_profile() {
    local profile_id="$1"
    local profile_name="$2"
    mkdir -p "$PTTOOLS_ETC"
    cat > "${PTTOOLS_ETC}/profile.env" << EOF
# PTtools wizard profile — $(date -Iseconds)
PT_PROFILE_ID=${profile_id}
PT_PROFILE_NAME=${profile_name}
DOCKER_DIR=${DOCKER_DIR}
DOWNLOADS_DIR=${DOWNLOADS_DIR}
PUID=${PUID}
PGID=${PGID}
TZ=${TZ}
EOF
    chmod 600 "${PTTOOLS_ETC}/profile.env"
    log_info "已写入 ${PTTOOLS_ETC}/profile.env"
}

wizard_needed() {
    [[ ! -f "${PTTOOLS_ETC}/wizard.state" ]]
}

wizard_run() {
    ui_box_title "首次向导 · 选一个开局姿势"
    echo -e "  告诉我你这台机器主要干什么，我会装对应最小/推荐栈。"
    echo
    echo -e "  ${WHITE}1.${NC} 轻量刷流     ${GRAY}QB + Vertex + IYUU + Watchtower${NC}"
    echo -e "  ${WHITE}2.${NC} 完整影音     ${GRAY}下载器 + Emby + *arr + Homepage${NC}"
    echo -e "  ${WHITE}3.${NC} 自动化 Arr   ${GRAY}Prowlarr/Sonarr/Radarr 全家桶${NC}"
    echo -e "  ${WHITE}4.${NC} 仅准备环境   ${GRAY}Docker + 目录 + 体检，不装应用${NC}"
    echo -e "  ${WHITE}5.${NC} 经典刷流编译 ${GRAY}原生 QB 4.3.8（可审计本地脚本）${NC}"
    echo -e "  ${WHITE}0.${NC} 跳过向导"
    echo
    local c
    read -r -p "请选择开局方案: " c

    ensure_config_env
    create_directories
    save_config_env

    case "$c" in
        1)
            wizard_save_profile "seedbox-lite" "轻量刷流"
            ensure_docker_installed || return 1
            catalog_load && catalog_install_stack seedbox-lite
            ;;
        2)
            wizard_save_profile "full-pt" "完整影音"
            ensure_docker_installed || return 1
            catalog_load && catalog_install_stack full-pt
            ;;
        3)
            wizard_save_profile "arr-suite" "Arr 自动化"
            ensure_docker_installed || return 1
            catalog_load && catalog_install_stack arr-suite
            ;;
        4)
            wizard_save_profile "env-only" "仅环境准备"
            ensure_docker_installed || true
            doctor_run
            ;;
        5)
            wizard_save_profile "classic-qb438" "经典 QB 4.3.8"
            install_qb438_classic
            ;;
        0|"")
            wizard_save_profile "skipped" "跳过"
            log_info "已跳过向导"
            ;;
        *)
            log_warn "无效选择，跳过"
            ;;
    esac
    wizard_mark_done
    echo
    log_info "向导结束。之后可随时从主菜单安装更多应用。"
}
