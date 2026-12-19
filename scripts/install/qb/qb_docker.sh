#!/bin/bash
# Official-ish qBittorrent via linuxserver Docker images

install_qb_docker() {
    local variant="${1:-latest}" # latest | 4.6.7
    local yml app_dir port name
    case "$variant" in
        4.6.7|467)
            yml="qbittorrent-4.6.7.yml"
            app_dir="qbittorrent"
            port="8080"
            name="qBittorrent 4.6.7 (官方发行 / linuxserver)"
            ;;
        *)
            yml="qbittorrent-latest.yml"
            app_dir="qbittorrent-latest"
            port="8090"
            name="qBittorrent Latest (官方发行 / linuxserver)"
            ;;
    esac

    echo -e "${CYAN}安装 ${name}${NC}"
    echo -e "${GRAY}镜像来源: linuxserver/qbittorrent（跟踪上游官方发布）${NC}"
    if ! confirm_yes "确认安装?"; then
        return 1
    fi
    ensure_docker_installed || return 1
    install_compose_app "$name" "$app_dir" "$yml" "$port"
}

show_qb_docker_menu() {
    echo -e "${WHITE}--- 官方发行（Docker）---${NC}"
    echo -e "  1) qBittorrent Latest  (linuxserver, 端口 8090)"
    echo -e "  2) qBittorrent 4.6.7   (linuxserver, 端口 8080)"
    echo -e "  0) 返回"
    local c
    read -r -p "请选择: " c
    case "$c" in
        1) install_qb_docker latest ;;
        2) install_qb_docker 4.6.7 ;;
        *) return ;;
    esac
}
