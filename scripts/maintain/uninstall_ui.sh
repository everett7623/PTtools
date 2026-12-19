#!/bin/bash
# Interactive uninstall using registry + docker

uninstall_docker_app_by_name() {
    local name="$1"
    local path="${DOCKER_DIR}/${name}"
    local cname="$name"

    local yml=""
    yml="$(find "$path" -maxdepth 1 -name '*.yml' 2>/dev/null | head -1)"
    if [[ -n "$yml" ]]; then
        cname="$(extract_container_name "$yml")"
        cname="${cname:-$name}"
    fi

    log_step "卸载 Docker 应用: $name"
    if docker ps -a --format '{{.Names}}' | grep -qE "^${cname}$|^${name}$"; then
        docker stop "$cname" 2>/dev/null || docker stop "$name" 2>/dev/null || true
        docker rm "$cname" 2>/dev/null || docker rm "$name" 2>/dev/null || true
    fi

    if [[ -d "$path" ]] && confirm_yes "是否删除数据目录 $path ?"; then
        rm -rf "$path"
    fi
    registry_remove "$name" "docker"
    log_info "已卸载 $name"
}

uninstall_native_qb() {
    log_step "卸载原生 qBittorrent..."
    if ! confirm_danger "将停止服务并删除二进制/配置，输入 yes"; then
        return 1
    fi
    systemctl stop qbittorrent 2>/dev/null || true
    systemctl disable qbittorrent 2>/dev/null || true
    rm -f /etc/systemd/system/qbittorrent.service
    rm -rf /etc/systemd/system/qbittorrent.service.d
    systemctl daemon-reload 2>/dev/null || true
    pkill -9 qbittorrent-nox 2>/dev/null || true
    rm -f /usr/local/bin/qbittorrent-nox
    if confirm_yes "删除 /home/qbittorrent 用户与数据?"; then
        userdel -r qbittorrent 2>/dev/null || true
        rm -rf /home/qbittorrent
    fi
    registry_remove "qbittorrent-4.3.8" "native"
    registry_remove "qbittorrent-4.3.9" "native"
    registry_remove "qbittorrent-jerry" "native"
    log_info "原生 QB 卸载完成"
}

show_uninstall_menu() {
    echo -e "${WHITE}--- 卸载 ---${NC}"
    echo "  1) 按登记列表选择卸载 Docker 应用"
    echo "  2) 卸载原生 qBittorrent"
    echo "  3) 调用完整卸载模块"
    echo "  0) 返回"
    local c
    read -r -p "请选择: " c
    case "$c" in
        1)
            registry_list
            local name
            read -r -p "输入要卸载的应用目录名: " name
            [[ -n "$name" ]] && uninstall_docker_app_by_name "$name"
            ;;
        2) uninstall_native_qb ;;
        3)
            local root="${PTTOOLS_ROOT:-}"
            local rel="scripts/uninstall/uninstall.sh"
            local mod=""
            if [[ -n "$root" && -f "${root}/${rel}" ]]; then
                mod="${root}/${rel}"
                bash "$mod" selective
            else
                mod="$(mktemp)"
                if curl -fsSL --retry 3 "${GITHUB_RAW}/${rel}" -o "$mod"; then
                    bash "$mod" selective
                else
                    log_error "无法下载 uninstall.sh"
                fi
                rm -f "$mod"
            fi
            ;;
        *) return ;;
    esac
}
