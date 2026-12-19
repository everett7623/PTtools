#!/bin/bash
# Vertex (Docker) + optional classic QB combo

install_vertex_docker() {
    echo -e "${CYAN}安装 Vertex（Docker）${NC}"
    ensure_docker_installed || return 1
    install_compose_app "Vertex" "vertex" "vertex.yml" "3333"
}

install_vertex_plus_qb() {
    local qb_ver="${1:-4.3.8}"
    echo -e "${CYAN}安装 Vertex + qBittorrent ${qb_ver}${NC}"
    if ! confirm_yes "先装 Vertex(Docker)，再装经典编译 QB ${qb_ver}?"; then
        return 1
    fi
    install_vertex_docker || log_warn "Vertex 安装失败，继续尝试 QB..."
    case "$qb_ver" in
        4.3.9) install_qb439_classic ;;
        *) install_qb438_classic ;;
    esac
}

show_vertex_combo_menu() {
    echo -e "${WHITE}--- Vertex 组合 ---${NC}"
    echo "  1) 仅 Vertex (Docker)"
    echo "  2) Vertex + QB 4.3.8 经典编译"
    echo "  3) Vertex + QB 4.3.9 经典编译"
    echo "  0) 返回"
    local c
    read -r -p "请选择: " c
    case "$c" in
        1) install_vertex_docker ;;
        2) install_vertex_plus_qb 4.3.8 ;;
        3) install_vertex_plus_qb 4.3.9 ;;
        *) return ;;
    esac
}
