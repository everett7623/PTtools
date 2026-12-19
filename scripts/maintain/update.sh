#!/bin/bash
# Update Docker apps managed by PTtools

update_all_docker_apps() {
    ensure_docker_installed || return 1
    log_step "更新所有已登记 Docker 应用..."
    local count=0
    if [[ -f "$PTTOOLS_INSTALLED" ]]; then
        while IFS='|' read -r name type path port ts extra; do
            [[ "$type" == "docker" ]] || continue
            [[ -d "$path" ]] || continue
            log_info "更新: $name"
            update_compose_app "$name" || log_warn "更新失败: $name"
            count=$((count + 1))
        done < "$PTTOOLS_INSTALLED"
    fi

    # Fallback: scan DOCKER_DIR
    if [[ $count -eq 0 && -d "$DOCKER_DIR" ]]; then
        local d
        for d in "$DOCKER_DIR"/*; do
            [[ -d "$d" ]] || continue
            local name
            name="$(basename "$d")"
            if find "$d" -maxdepth 1 -name '*.yml' | grep -q .; then
                update_compose_app "$name" || true
                count=$((count + 1))
            fi
        done
    fi
    log_info "更新完成，处理 ${count} 个应用"
    echo -e "${GRAY}提示: 也可安装 Watchtower 自动拉取更新。${NC}"
}

update_single_docker_app() {
    local name="$1"
    if [[ -z "$name" ]]; then
        read -r -p "输入应用目录名 (如 emby): " name
    fi
    [[ -n "$name" ]] || return 1
    update_compose_app "$name"
}

show_update_menu() {
    echo -e "${WHITE}--- 应用更新 ---${NC}"
    echo "  1) 更新全部 Docker 应用"
    echo "  2) 更新单个应用"
    echo "  0) 返回"
    local c
    read -r -p "请选择: " c
    case "$c" in
        1) update_all_docker_apps ;;
        2) update_single_docker_app ;;
        *) return ;;
    esac
}
