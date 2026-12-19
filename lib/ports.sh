#!/bin/bash
# Port conflict detection

port_is_listening() {
    local port="$1"
    if command -v ss &>/dev/null; then
        ss -tuln 2>/dev/null | grep -qE ":${port}[[:space:]]"
        return $?
    fi
    if command -v netstat &>/dev/null; then
        netstat -tuln 2>/dev/null | grep -qE ":${port}[[:space:]]"
        return $?
    fi
    # Fallback: try bind via bash /dev/tcp is client-only; assume free
    return 1
}

port_check_available() {
    local port="$1"
    [[ "$port" =~ ^[0-9]+$ ]] || return 0
    if port_is_listening "$port"; then
        log_warn "端口 ${port} 已被占用"
        # Show who
        if command -v ss &>/dev/null; then
            ss -tulnp 2>/dev/null | grep -E ":${port}[[:space:]]" | head -3 || true
        fi
        return 1
    fi
    return 0
}

port_scan_catalog_conflicts() {
    catalog_load 2>/dev/null || true
    echo -e "${CYAN}扫描目录中声明的常用端口...${NC}"
    local id p conflicts=0
    for id in "${CAT_IDS[@]:-}"; do
        p="${CAT_PORT[$id]}"
        [[ "$p" == "N/A" || -z "$p" ]] && continue
        if port_is_listening "$p"; then
            echo -e "  ${RED}占用${NC}  :${p}  ← ${CAT_NAME[$id]} ($id)"
            conflicts=$((conflicts + 1))
        else
            echo -e "  ${GREEN}空闲${NC}  :${p}  ← ${CAT_NAME[$id]}"
        fi
    done
    echo -e "${YELLOW}冲突数: ${conflicts}${NC}"
}

# Suggest next free port starting from base
port_suggest_free() {
    local base="$1"
    local i
    for i in $(seq 0 50); do
        local p=$((base + i))
        if ! port_is_listening "$p"; then
            echo "$p"
            return 0
        fi
    done
    echo "$base"
}
