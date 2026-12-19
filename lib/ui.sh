#!/bin/bash
# Terminal UI helpers — boxes, headers, live status strip

ui_cols() {
    tput cols 2>/dev/null || echo 80
}

ui_hline() {
    local c="${1:--}"
    local n
    n="$(ui_cols)"
    (( n > 80 )) && n=80
    printf '%*s\n' "$n" '' | tr ' ' "$c"
}

ui_box_title() {
    local title="$1"
    echo -e "${CYAN}"
    ui_hline "="
    printf "  %s\n" "$title"
    ui_hline "="
    echo -e "${NC}"
}

ui_kv() {
    printf "  ${GRAY}%-14s${NC} %s\n" "$1" "$2"
}

# Compact system pulse for menu header
ui_status_strip() {
    local docker_s="—" compose_s="—" disk_s="—" load_s="—"
    if command -v docker &>/dev/null; then
        local n
        n="$(docker ps -q 2>/dev/null | wc -l | tr -d ' ')"
        docker_s="up/${n}容器"
    else
        docker_s="未安装"
    fi
    if docker compose version &>/dev/null 2>&1 || command -v docker-compose &>/dev/null; then
        compose_s="ok"
    else
        compose_s="缺"
    fi
    if command -v df &>/dev/null; then
        disk_s="$(df -h / 2>/dev/null | awk 'NR==2{print $5}')"
    fi
    if [[ -r /proc/loadavg ]]; then
        load_s="$(awk '{print $1}' /proc/loadavg)"
    fi
    local installed=0
    if [[ -f "${PTTOOLS_INSTALLED:-/etc/pttools/installed.list}" ]]; then
        installed="$(grep -c '|' "${PTTOOLS_INSTALLED}" 2>/dev/null || true)"
        installed="${installed:-0}"
    fi

    echo -e "${GRAY}· Docker:${NC} ${docker_s}  ${GRAY}· Compose:${NC} ${compose_s}  ${GRAY}· 磁盘:${NC} ${disk_s}  ${GRAY}· 负载:${NC} ${load_s}  ${GRAY}· 已登记:${NC} ${installed}"
}

ui_menu_item() {
    local num="$1" title="$2" hint="${3:-}"
    if [[ -n "$hint" ]]; then
        echo -e "  ${WHITE}${num}.${NC} ${title}  ${GRAY}${hint}${NC}"
    else
        echo -e "  ${WHITE}${num}.${NC} ${title}"
    fi
}

ui_section() {
    echo -e "${CYAN}  [$1]${NC}"
}

ui_banner_v3() {
    clear
    echo -e "${CYAN}"
    cat << 'EOF'
  ____ _____ _              _
 |  _ \_   _| |_ ___   ___ | |___
 | |_) || | | __/ _ \ / _ \| / __|
 |  __/ | | | || (_) | (_) | \__ \
 |_|    |_|  \__\___/ \___/|_|___/
EOF
    echo -e "${NC}"
    echo -e "  ${WHITE}PTtools ${PTTOOLS_VERSION}${NC}  ·  声明式目录 · 诊断 · 向导 · 面板"
    echo -e "  ${GRAY}作者 everettlabs  ·  MIT${NC}"
    ui_hline "-"
    ui_status_strip
    ui_hline "-"
    echo
}
