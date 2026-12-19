#!/bin/bash
# Third-party enhanced seedbox installer wrapper (jerry048/Dedicated-Seedbox)
# Explicitly labeled as community/third-party — not silent curl|bash as "official".

install_qb_jerry_enhanced() {
    echo -e "${CYAN}社区增强一键（第三方）${NC}"
    echo -e "${YELLOW}作者: jerry048${NC}"
    echo -e "${YELLOW}仓库: https://github.com/jerry048/Dedicated-Seedbox${NC}"
    echo -e "${GRAY}说明: 知名盒子脚本，可编译指定 QB + libtorrent，并可选 BBRx / autobrr 等。${NC}"
    echo -e "${RED}风险: 将执行远程第三方脚本；请自行评估信任。${NC}"
    echo

    if ! confirm_danger "确认信任并执行第三方脚本？请输入 yes"; then
        log_warn "已取消"
        return 1
    fi

    prompt_credentials admin
    local cache_size libtorrent_ver
    local install_autobrr="n" install_autoremove="n" enable_bbrx="n"

    if [[ "$PTTOOLS_NONINTERACTIVE" == "1" ]]; then
        cache_size="${PTTOOLS_CACHE_SIZE:-3}"
        libtorrent_ver="${PTTOOLS_LIBTORRENT:-v1.2.20}"
    else
        read -r -p "磁盘缓存 GB [默认 3]: " cache_size
        cache_size="${cache_size:-3}"
        read -r -p "libtorrent 版本 [默认 v1.2.20]: " libtorrent_ver
        libtorrent_ver="${libtorrent_ver:-v1.2.20}"
        read -r -p "安装 autobrr? [y/N]: " install_autobrr
        read -r -p "安装 autoremove-torrents? [y/N]: " install_autoremove
        read -r -p "启用 BBRx? [y/N]: " enable_bbrx
    fi

    local -a args=(-u "$QB_USER" -p "$QB_PASS" -c "$cache_size" -q 4.3.9 -l "$libtorrent_ver")
    [[ "$install_autobrr" =~ ^[Yy]$ ]] && args+=(-b)
    [[ "$install_autoremove" =~ ^[Yy]$ ]] && args+=(-r)
    [[ "$enable_bbrx" =~ ^[Yy]$ ]] && args+=(-x)

    local tmp
    tmp="$(mktemp)"
    local url="https://raw.githubusercontent.com/jerry048/Dedicated-Seedbox/main/Install.sh"
    log_safe "下载并执行第三方脚本 jerry048 Dedicated-Seedbox (用户=$QB_USER)"
    if ! curl -fsSL --retry 3 "$url" -o "$tmp"; then
        rm -f "$tmp"
        log_error "下载第三方脚本失败: $url"
        return 1
    fi

    echo -e "${BLUE}即将执行社区脚本...${NC}"
    local rc=0
    bash "$tmp" "${args[@]}" || rc=$?
    rm -f "$tmp"

    if [[ $rc -eq 0 ]]; then
        registry_add "qbittorrent-jerry" "native" "/home/${QB_USER}" "" "jerry048-dedicated-seedbox"
        show_install_summary "jerry048 社区增强安装完成" "" "/home/${QB_USER}" "$QB_USER"
        return 0
    fi
    log_error "第三方脚本执行失败 (exit=$rc)"
    return 1
}
