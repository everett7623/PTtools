#!/bin/bash
# Quick health alerts for disk, docker daemon, memory

telemetry_collect() {
    TELEM_ALERTS=()
    TELEM_DISK_PCT=""
    TELEM_MEM_AVAIL_MB=""
    TELEM_DOCKER_OK=0

    if command -v df &>/dev/null; then
        TELEM_DISK_PCT="$(df -P / 2>/dev/null | awk 'NR==2{gsub(/%/,""); print $5}')"
        if [[ -n "$TELEM_DISK_PCT" && "$TELEM_DISK_PCT" -ge 90 ]]; then
            TELEM_ALERTS+=("磁盘 / 已用 ${TELEM_DISK_PCT}%")
        fi
    fi

    if [[ -r /proc/meminfo ]]; then
        TELEM_MEM_AVAIL_MB="$(awk '/MemAvailable/{printf "%d", $2/1024}' /proc/meminfo)"
        if [[ -n "$TELEM_MEM_AVAIL_MB" && "$TELEM_MEM_AVAIL_MB" -lt 512 ]]; then
            TELEM_ALERTS+=("可用内存不足 ${TELEM_MEM_AVAIL_MB}MB")
        fi
    fi

    if command -v docker &>/dev/null; then
        if docker info &>/dev/null 2>&1; then
            TELEM_DOCKER_OK=1
        else
            TELEM_ALERTS+=("Docker daemon 未响应")
        fi
    fi
}

telemetry_print_alerts() {
    telemetry_collect
    if [[ ${#TELEM_ALERTS[@]} -eq 0 ]]; then
        echo -e "  ${GREEN}无紧急告警${NC}"
        return 0
    fi
    local a
    for a in "${TELEM_ALERTS[@]}"; do
        echo -e "  ${RED}!${NC} $a"
    done
    return 1
}