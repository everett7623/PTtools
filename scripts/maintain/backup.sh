#!/bin/bash
# Backup / restore PTtools configs

backup_pttools() {
    local stamp
    stamp="$(date +%Y%m%d_%H%M%S)"
    local dest="${PTTOOLS_BACKUP_ROOT}/${stamp}"
    mkdir -p "$dest"

    log_step "备份到 $dest ..."
    [[ -f "$PTTOOLS_CONFIG" ]] && cp -a "$PTTOOLS_CONFIG" "$dest/"
    [[ -f "$PTTOOLS_INSTALLED" ]] && cp -a "$PTTOOLS_INSTALLED" "$dest/"

    if [[ -d "$DOCKER_DIR" ]]; then
        # Pack each app config dir
        local app
        for app in "$DOCKER_DIR"/*; do
            [[ -d "$app/config" ]] || continue
            local name
            name="$(basename "$app")"
            tar -C "$DOCKER_DIR" -czf "${dest}/${name}_config.tar.gz" "${name}/config" 2>>"$PTTOOLS_LOG_FILE" || true
        done
    fi

    # Native qb config
    if [[ -d /home/qbittorrent/.config/qBittorrent ]]; then
        tar -C /home/qbittorrent -czf "${dest}/qbittorrent_native_config.tar.gz" .config/qBittorrent 2>>"$PTTOOLS_LOG_FILE" || true
    fi

    log_info "备份完成: $dest"
    echo "$dest"
}

restore_pttools_list() {
    echo -e "${WHITE}可用备份:${NC}"
    if [[ ! -d "$PTTOOLS_BACKUP_ROOT" ]] || [[ -z "$(ls -A "$PTTOOLS_BACKUP_ROOT" 2>/dev/null)" ]]; then
        log_warn "没有备份"
        return 1
    fi
    local i=1
    local -a dirs=()
    local d
    for d in "$PTTOOLS_BACKUP_ROOT"/*; do
        [[ -d "$d" ]] || continue
        dirs+=("$d")
        echo "  $i) $(basename "$d")"
        i=$((i + 1))
    done
    local choice
    read -r -p "选择备份编号 (0 取消): " choice
    [[ "$choice" == "0" || -z "$choice" ]] && return 1
    if ! [[ "$choice" =~ ^[0-9]+$ ]] || (( choice < 1 || choice > ${#dirs[@]} )); then
        log_error "无效选择: $choice"
        return 1
    fi
    local idx=$((choice - 1))
    local src="${dirs[$idx]}"
    [[ -d "$src" ]] || { log_error "无效选择"; return 1; }

    if ! confirm_danger "恢复将覆盖现有配置，输入 yes 确认"; then
        return 1
    fi

    [[ -f "$src/config.env" ]] && cp -a "$src/config.env" "$PTTOOLS_CONFIG"
    [[ -f "$src/installed.list" ]] && cp -a "$src/installed.list" "$PTTOOLS_INSTALLED"

    local tarball
    for tarball in "$src"/*_config.tar.gz; do
        [[ -f "$tarball" ]] || continue
        tar -C "$DOCKER_DIR" -xzf "$tarball" 2>>"$PTTOOLS_LOG_FILE" || true
    done
    if [[ -f "$src/qbittorrent_native_config.tar.gz" ]]; then
        mkdir -p /home/qbittorrent
        tar -C /home/qbittorrent -xzf "$src/qbittorrent_native_config.tar.gz" 2>>"$PTTOOLS_LOG_FILE" || true
    fi
    log_info "已从 $src 恢复"
}

show_backup_menu() {
    echo -e "${WHITE}--- 备份 / 恢复 ---${NC}"
    echo "  1) 立即备份配置"
    echo "  2) 从备份恢复"
    echo "  0) 返回"
    local c
    read -r -p "请选择: " c
    case "$c" in
        1) backup_pttools ;;
        2) restore_pttools_list ;;
        *) return ;;
    esac
}
