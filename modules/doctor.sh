#!/bin/bash
# PTtools Doctor — environment health check

doctor_run() {
    ui_box_title "PTtools Doctor · 环境体检"
    local score=0 max=10
    local issues=()

    # 1 root
    if [[ $EUID -eq 0 ]]; then
        echo -e "  ${GREEN}✓${NC} root 权限"
        score=$((score + 1))
    else
        echo -e "  ${RED}✗${NC} 非 root"
        issues+=("请使用 sudo/root 运行")
    fi

    # 2 distro
    if [[ -n "${DISTRO:-}" ]]; then
        echo -e "  ${GREEN}✓${NC} 系统识别: $DISTRO ($PM)"
        score=$((score + 1))
    else
        check_system 2>/dev/null || true
        if [[ -n "${DISTRO:-}" ]]; then
            echo -e "  ${GREEN}✓${NC} 系统识别: $DISTRO"
            score=$((score + 1))
        else
            echo -e "  ${RED}✗${NC} 无法识别系统"
            issues+=("仅支持 Debian/Ubuntu/CentOS")
        fi
    fi

    # 3 tools
    local missing=()
    for t in curl wget; do
        command -v "$t" &>/dev/null || missing+=("$t")
    done
    if [[ ${#missing[@]} -eq 0 ]]; then
        echo -e "  ${GREEN}✓${NC} 基础工具 curl/wget"
        score=$((score + 1))
    else
        echo -e "  ${RED}✗${NC} 缺少: ${missing[*]}"
        issues+=("安装基础工具")
    fi

    # 4 docker
    if command -v docker &>/dev/null && docker info &>/dev/null 2>&1; then
        echo -e "  ${GREEN}✓${NC} Docker 可用 ($(docker --version | head -1))"
        score=$((score + 1))
    elif command -v docker &>/dev/null; then
        echo -e "  ${YELLOW}!${NC} Docker 已装但 daemon 未就绪"
        issues+=("systemctl start docker")
    else
        echo -e "  ${YELLOW}!${NC} Docker 未安装（原生 QB 可不装）"
    fi

    # 5 compose
    if [[ -n "$(docker_compose_bin 2>/dev/null)" ]]; then
        echo -e "  ${GREEN}✓${NC} Docker Compose 可用"
        score=$((score + 1))
    else
        echo -e "  ${YELLOW}!${NC} Compose 不可用"
    fi

    # 6 network github
    if curl -fsI --connect-timeout 5 https://raw.githubusercontent.com &>/dev/null; then
        echo -e "  ${GREEN}✓${NC} GitHub raw 可达"
        score=$((score + 1))
    else
        echo -e "  ${RED}✗${NC} GitHub raw 不可达"
        issues+=("检查网络/代理/DNS")
    fi

    # 7 disk space
    local avail
    avail="$(df -Pm / 2>/dev/null | awk 'NR==2{print $4}')"
    if [[ -n "$avail" && "$avail" -gt 2048 ]]; then
        echo -e "  ${GREEN}✓${NC} 根分区剩余 ${avail}MB"
        score=$((score + 1))
    else
        echo -e "  ${YELLOW}!${NC} 磁盘空间偏低 (${avail:-?}MB)"
        issues+=("清理磁盘或扩容")
    fi

    # 8 dirs
    if [[ -d "$DOCKER_DIR" && -d "$DOWNLOADS_DIR" ]]; then
        echo -e "  ${GREEN}✓${NC} 目录就绪 $DOCKER_DIR / $DOWNLOADS_DIR"
        score=$((score + 1))
    else
        echo -e "  ${YELLOW}!${NC} 数据目录未完全创建"
        create_directories 2>/dev/null || true
    fi

    # 9 config
    if [[ -f "$PTTOOLS_CONFIG" ]]; then
        echo -e "  ${GREEN}✓${NC} 配置文件 $PTTOOLS_CONFIG"
        score=$((score + 1))
    else
        echo -e "  ${YELLOW}!${NC} 尚无 config.env（首次运行会生成）"
    fi

    # 10 catalog
    if catalog_load 2>/dev/null; then
        echo -e "  ${GREEN}✓${NC} 应用目录 ${#CAT_IDS[@]} apps / ${#STACK_IDS[@]} stacks"
        score=$((score + 1))
    else
        echo -e "  ${RED}✗${NC} 应用目录加载失败"
        issues+=("检查 catalog/ 或网络")
    fi

    echo
    echo -e "  健康分: ${WHITE}${score}/${max}${NC}"
    if [[ ${#issues[@]} -gt 0 ]]; then
        echo -e "  ${YELLOW}建议:${NC}"
        local i
        for i in "${issues[@]}"; do echo -e "    · $i"; done
    else
        echo -e "  ${GREEN}一切看起来不错。${NC}"
    fi
    echo
}
