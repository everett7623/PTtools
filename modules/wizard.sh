#!/bin/bash
# First-run / profile wizard

wizard_mark_done() {
    mkdir -p "$PTTOOLS_ETC"
    echo "wizard_completed=$(date -Iseconds)" >> "${PTTOOLS_ETC}/wizard.state"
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
            ensure_docker_installed || return 1
            catalog_load && catalog_install_stack seedbox-lite
            ;;
        2)
            ensure_docker_installed || return 1
            catalog_load && catalog_install_stack full-pt
            ;;
        3)
            ensure_docker_installed || return 1
            catalog_load && catalog_install_stack arr-suite
            ;;
        4)
            ensure_docker_installed || true
            doctor_run
            ;;
        5)
            install_qb438_classic
            ;;
        0|"")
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
