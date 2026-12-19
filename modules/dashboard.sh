#!/bin/bash
# Live status dashboard

dashboard_show() {
    ui_box_title "控制面板 · Dashboard"

    if declare -f telemetry_print_alerts &>/dev/null; then
        echo -e "${CYAN}  告警${NC}"
        telemetry_print_alerts || true
        echo
    fi

    ui_kv "版本" "$PTTOOLS_VERSION"
    ui_kv "Docker 目录" "$DOCKER_DIR"
    ui_kv "下载目录" "$DOWNLOADS_DIR"
    ui_kv "日志" "$LOG_DIR"
    echo

    echo -e "${CYAN}  容器运行中${NC}"
    if command -v docker &>/dev/null; then
        local lines
        lines="$(docker ps --format 'table {{.Names}}\t{{.Status}}\t{{.Ports}}' 2>/dev/null)"
        if [[ -n "$lines" ]]; then
            echo "$lines" | sed 's/^/  /'
        else
            echo -e "  ${GRAY}(无运行中容器)${NC}"
        fi
    else
        echo -e "  ${GRAY}Docker 未安装${NC}"
    fi
    echo

    echo -e "${CYAN}  安装登记${NC}"
    if [[ -f "$PTTOOLS_INSTALLED" && -s "$PTTOOLS_INSTALLED" ]]; then
        registry_list | sed 's/^/  /'
    else
        echo -e "  ${GRAY}(空)${NC}"
    fi
    echo

    echo -e "${CYAN}  原生 qBittorrent${NC}"
    if systemctl is-active --quiet qbittorrent 2>/dev/null; then
        echo -e "  ${GREEN}systemd qbittorrent: active${NC}"
    elif pgrep -x qbittorrent-nox &>/dev/null; then
        echo -e "  ${GREEN}进程 qbittorrent-nox 运行中${NC}"
    else
        echo -e "  ${GRAY}未检测到原生 QB 服务${NC}"
    fi
    echo

    echo -e "${CYAN}  资源${NC}"
    if [[ -r /proc/meminfo ]]; then
        local mem
        mem="$(awk '/MemAvailable/{printf "%.1f", $2/1024/1024}' /proc/meminfo)"
        ui_kv "可用内存" "${mem}G"
    fi
    ui_kv "磁盘 /" "$(df -h / 2>/dev/null | awk 'NR==2{print $3"/"$2" ("$5")"}')"
    ui_kv "负载" "$(uptime 2>/dev/null | sed 's/.*load average: //')"
    echo
}
