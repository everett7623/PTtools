#!/bin/bash
# Docker + Compose bootstrap for PTtools

install_docker_engine() {
    if command -v docker &>/dev/null; then
        log_info "Docker 已安装: $(docker --version | head -n1)"
        return 0
    fi

    log_step "安装 Docker..."
    if ! command -v curl &>/dev/null; then
        install_base_tools || return 1
    fi

    echo -e "${YELLOW}选择 Docker 安装源:${NC}"
    echo "  1) 官方 get.docker.com"
    echo "  2) 阿里云镜像（国内推荐）"
    local choice="1"
    if [[ "$PTTOOLS_NONINTERACTIVE" != "1" ]]; then
        read -r -p "请选择 [1-2, 默认1]: " choice
        choice="${choice:-1}"
    fi

    local ok=0
    if [[ "$choice" == "2" ]]; then
        if curl -fsSL https://get.docker.com | bash -s docker --mirror Aliyun &>> "$PTTOOLS_LOG_FILE"; then
            ok=1
        fi
    else
        if curl -fsSL https://get.docker.com | bash -s docker &>> "$PTTOOLS_LOG_FILE"; then
            ok=1
        fi
    fi

    if [[ $ok -ne 1 ]]; then
        log_error "Docker 安装失败，请检查网络"
        return 1
    fi

    systemctl enable docker &>> "$PTTOOLS_LOG_FILE" || true
    systemctl start docker &>> "$PTTOOLS_LOG_FILE" || true

    if command -v docker &>/dev/null; then
        log_info "Docker 安装成功"
        registry_add "docker" "system" "/usr/bin/docker" "" "engine"
        return 0
    fi
    log_error "Docker 安装后仍不可用"
    return 1
}

install_docker_compose_tool() {
    if docker compose version &>/dev/null || command -v docker-compose &>/dev/null; then
        log_info "Docker Compose 已可用"
        return 0
    fi

    log_step "安装 Docker Compose..."
    local ver
    ver="$(curl -fsSL https://api.github.com/repos/docker/compose/releases/latest 2>/dev/null | grep '"tag_name"' | head -1 | cut -d'"' -f4)"
    ver="${ver:-v2.29.7}"
    local url="https://github.com/docker/compose/releases/download/${ver}/docker-compose-$(uname -s)-$(uname -m)"
    if curl -fsSL "$url" -o /usr/local/bin/docker-compose &>> "$PTTOOLS_LOG_FILE"; then
        chmod +x /usr/local/bin/docker-compose
        log_info "Docker Compose 安装成功 ($ver)"
        return 0
    fi
    log_warn "独立 docker-compose 安装失败；若 Docker 较新可使用 docker compose 插件"
    return 1
}

ensure_docker_installed() {
    install_docker_engine || return 1
    install_docker_compose_tool || true
    if [[ -z "$(docker_compose_bin)" ]]; then
        log_error "未找到 docker compose / docker-compose"
        return 1
    fi
    return 0
}

check_docker_status() {
    log_step "检查 Docker 状态..."
    if command -v docker &>/dev/null; then
        log_info "Docker: $(docker --version | head -n1)"
    else
        log_warn "Docker: 未安装"
    fi
    local bin
    bin="$(docker_compose_bin)"
    if [[ -n "$bin" ]]; then
        log_info "Compose: 可用 ($bin)"
    else
        log_warn "Compose: 未安装"
    fi
}

# Resolve compose file: local repo first, then GitHub raw (flat path)
fetch_compose_file() {
    local yml_file="$1"
    local dest="$2"
    local root="${PTTOOLS_ROOT:-}"
    local local_path=""

    if [[ -n "$root" && -f "$root/configs/docker-compose/${yml_file}" ]]; then
        local_path="$root/configs/docker-compose/${yml_file}"
        cp "$local_path" "$dest"
        log_info "使用本地 Compose: ${yml_file}"
        return 0
    fi

    local url="${GITHUB_RAW}/configs/docker-compose/${yml_file}"
    log_step "下载 Compose: $url"
    if curl -fsSL --retry 3 --retry-delay 2 "$url" -o "$dest" &>> "$PTTOOLS_LOG_FILE"; then
        log_info "Compose 下载成功: ${yml_file}"
        return 0
    fi
    log_error "Compose 下载失败: $url"
    return 1
}

# Ensure shared Docker bridge network exists (used as external: true by compose templates)
ensure_docker_network() {
    local net="${1:-pttools}"
    if ! docker network inspect "$net" &>/dev/null; then
        log_step "创建共享 Docker 网络: ${net}"
        if ! docker network create --driver bridge "$net" &>> "$PTTOOLS_LOG_FILE"; then
            log_error "创建 Docker 网络 ${net} 失败"
            return 1
        fi
    fi
    return 0
}

# Rewrite root /opt/docker and /opt/downloads prefixes without collapsing subpaths or cross-app mounts;
# inject PUID/PGID/TZ + random secrets
patch_compose_paths() {
    local file="$1"
    local app_dir="$2"

    # Replace root prefixes only (preserving /config, /data, /db, /media and cross-app mounts like /opt/docker/radarr/movies)
    sed -i "s|/opt/docker|${DOCKER_DIR}|g" "$file"
    sed -i "s|/opt/downloads|${DOWNLOADS_DIR}|g" "$file"

    # Explicit env/path placeholders if present
    sed -i "s|__PT_DOCKER_DIR__|${DOCKER_DIR}|g" "$file"
    sed -i "s|__PT_DOWNLOADS_DIR__|${DOWNLOADS_DIR}|g" "$file"
    sed -i "s|__PT_APP_DIR__|${app_dir}|g" "$file"
    sed -i "s|__PUID__|${PUID}|g" "$file"
    sed -i "s|__PGID__|${PGID}|g" "$file"
    sed -i "s|__TZ__|${TZ}|g" "$file"
    # Legacy literal PUID/PGID/UID/GID/TZ → runtime values
    sed -i -E "s/PUID=[0-9]+/PUID=${PUID}/g" "$file"
    sed -i -E "s/PGID=[0-9]+/PGID=${PGID}/g" "$file"
    sed -i -E "s/([[:space:]-])UID=[0-9]+/\1UID=${PUID}/g" "$file"
    sed -i -E "s/([[:space:]-])GID=[0-9]+/\1GID=${PGID}/g" "$file"
    sed -i -E "s/AUDIOBOOKSHELF_UID=[0-9]+/AUDIOBOOKSHELF_UID=${PUID}/g" "$file"
    sed -i -E "s/AUDIOBOOKSHELF_GID=[0-9]+/AUDIOBOOKSHELF_GID=${PGID}/g" "$file"
    sed -i -E "s|TZ=Asia/Shanghai|TZ=${TZ}|g" "$file"

    patch_compose_secrets "$file"
}

# Inject random secrets for placeholders; print once (not written to log file)
patch_compose_secrets() {
    local file="$1"
    local has_pass=0 has_rpc=0 has_db=0 has_root=0
    grep -q '__PT_PASS__' "$file" 2>/dev/null && has_pass=1
    grep -q '__PT_RPC_SECRET__' "$file" 2>/dev/null && has_rpc=1
    grep -q '__PT_DB_PASS__' "$file" 2>/dev/null && has_db=1
    grep -q '__PT_DB_ROOT_PASS__' "$file" 2>/dev/null && has_root=1
    [[ $has_pass -eq 0 && $has_rpc -eq 0 && $has_db -eq 0 && $has_root -eq 0 ]] && return 0

    local pass rpc db root
    pass="$(generate_password 16)"
    rpc="$(generate_password 24)"
    db="$(generate_password 20)"
    root="$(generate_password 20)"
    sed -i "s|__PT_PASS__|${pass}|g" "$file"
    sed -i "s|__PT_RPC_SECRET__|${rpc}|g" "$file"
    sed -i "s|__PT_DB_PASS__|${db}|g" "$file"
    sed -i "s|__PT_DB_ROOT_PASS__|${root}|g" "$file"

    echo -e "${YELLOW}已注入随机凭据（仅显示一次，请立即保存）:${NC}"
    [[ $has_pass -eq 1 ]] && echo -e "  应用密码 / WebUI: ${WHITE}${pass}${NC}"
    [[ $has_rpc -eq 1 ]] && echo -e "  RPC Secret:       ${WHITE}${rpc}${NC}"
    [[ $has_db -eq 1 ]] && echo -e "  DB 密码:          ${WHITE}${db}${NC}"
    [[ $has_root -eq 1 ]] && echo -e "  DB root 密码:     ${WHITE}${root}${NC}"
    log_safe "compose secrets injected for $(basename "$file")"
}

extract_container_name() {
    local file="$1"
    grep -E '^\s*container_name:' "$file" | head -1 | awk '{print $2}' | tr -d '"' | tr -d "'"
}

install_compose_app() {
    local app_name="$1"
    local app_dir="$2"
    local yml_file="$3"
    local port="${4:-N/A}"

    ensure_docker_installed || return 1

    local app_root="${DOCKER_DIR}/${app_dir}"
    local app_config="${app_root}/config"
    ensure_dir_perms "$app_config"
    ensure_dir_perms "$DOWNLOADS_DIR"

    local compose_path="${app_root}/${yml_file}"
    mkdir -p "$app_root"
    fetch_compose_file "$yml_file" "$compose_path" || return 1
    patch_compose_paths "$compose_path" "$app_dir"

    # Ensure single-file bind mounts exist as files (avoid Docker creating directories for them)
    if grep -q "${app_root}/database.db:" "$compose_path" 2>/dev/null && [[ ! -e "${app_root}/database.db" ]]; then
        touch "${app_root}/database.db"
        chown "${PUID}:${PGID}" "${app_root}/database.db" 2>/dev/null || true
    fi

    # Ensure shared external network exists when referenced by compose
    if grep -qE '^[[:space:]]*name:[[:space:]]*pttools[[:space:]]*$' "$compose_path" 2>/dev/null; then
        ensure_docker_network "pttools" || return 1
    fi

    local dc
    dc="$(docker_compose_bin)"
    local prev
    prev="$(pwd)"
    cd "$app_root" || return 1

    log_step "启动 ${app_name}..."
    if ! $dc -f "$yml_file" up -d &>> "$PTTOOLS_LOG_FILE"; then
        log_error "${app_name} 启动失败，详见 $PTTOOLS_LOG_FILE"
        cd "$prev" || true
        return 1
    fi
    cd "$prev" || true

    local cname
    cname="$(extract_container_name "$compose_path")"
    cname="${cname:-$app_dir}"
    sleep 3
    if docker ps --format '{{.Names}}' | grep -qx "$cname"; then
        log_info "容器 ${cname} 运行中"
    else
        # fuzzy match
        if docker ps --format '{{.Names}}' | grep -q "$cname"; then
            log_info "容器匹配运行中: ${cname}"
        else
            log_warn "未能确认容器 ${cname} 状态，请手动 docker ps 检查"
        fi
    fi

    registry_add "$app_dir" "docker" "$app_root" "$port" "$yml_file"
    local url=""
    if [[ "$port" != "N/A" && -n "$port" ]]; then
        url="http://$(get_server_ip_hint):${port}"
    fi
    show_install_summary "${app_name} 安装成功" "$url" "$app_root" ""
    return 0
}

update_compose_app() {
    local app_dir="$1"
    local app_root="${DOCKER_DIR}/${app_dir}"
    [[ -d "$app_root" ]] || { log_error "未找到 $app_root"; return 1; }
    local yml
    yml="$(find "$app_root" -maxdepth 1 -name '*.yml' | head -1)"
    [[ -n "$yml" ]] || { log_error "未找到 compose 文件"; return 1; }
    local dc
    dc="$(docker_compose_bin)"
    local prev
    prev="$(pwd)"
    cd "$app_root" || return 1
    if ! $dc -f "$(basename "$yml")" pull &>> "$PTTOOLS_LOG_FILE"; then
        log_error "拉取镜像失败: $app_dir（详见 $PTTOOLS_LOG_FILE）"
        cd "$prev" || true
        return 1
    fi
    if ! $dc -f "$(basename "$yml")" up -d &>> "$PTTOOLS_LOG_FILE"; then
        log_error "重启容器失败: $app_dir（详见 $PTTOOLS_LOG_FILE）"
        cd "$prev" || true
        return 1
    fi
    cd "$prev" || true
    log_info "已更新: $app_dir"
}
