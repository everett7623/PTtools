#!/bin/bash
# Classic PT compile installers — official qBittorrent source tags + libtorrent 1.2.x
# Prefer local audited scripts under scripts/install/qb/

run_local_or_remote_qb() {
    local version="$1" # 4.3.8 | 4.3.9
    local local_script remote_url remote_label
    local root="${PTTOOLS_ROOT:-}"

    case "$version" in
        4.3.8)
            local_script="${root}/scripts/install/qb/qb438_local.sh"
            remote_url="https://raw.githubusercontent.com/everett7623/PTtools/main/scripts/install/qb/qb438_local.sh"
            remote_label="PTtools 本地改编（源自 iniwex5/NC_QB438，可审计）"
            ;;
        4.3.9)
            local_script="${root}/scripts/install/qb/qb439_local.sh"
            remote_url="https://raw.githubusercontent.com/everett7623/PTtools/main/scripts/install/qb/qb439_local.sh"
            remote_label="PTtools 本地改编（经典 4.3.9 + libtorrent 1.2.x）"
            ;;
        *)
            log_error "未知版本: $version"
            return 1
            ;;
    esac

    echo -e "${CYAN}经典 PT 编译安装: qBittorrent ${version}${NC}"
    echo -e "${GRAY}性质: 官方源码标签编译（非 apt 官方二进制）；libtorrent 1.2.x 系，适合刷流${NC}"
    echo -e "${GRAY}脚本: ${remote_label}${NC}"

    prompt_credentials admin
    local web_port bt_port
    if [[ "$PTTOOLS_NONINTERACTIVE" == "1" ]]; then
        web_port="${PTTOOLS_WEB_PORT:-8080}"
        bt_port="${PTTOOLS_BT_PORT:-8999}"
    else
        read -r -p "WebUI 端口 [默认 8080]: " web_port
        web_port="${web_port:-8080}"
        read -r -p "BT 端口 [默认 8999]: " bt_port
        bt_port="${bt_port:-8999}"
    fi

    if ! confirm_yes "确认以用户 ${QB_USER} 安装 qBittorrent ${version}?"; then
        return 1
    fi

    export PTTOOLS_QB_USER="$QB_USER"
    export PTTOOLS_QB_PASS="$QB_PASS"
    export PTTOOLS_QB_WEB_PORT="$web_port"
    export PTTOOLS_QB_BT_PORT="$bt_port"

    local script_to_run=""
    if [[ -n "$root" && -f "$local_script" ]]; then
        script_to_run="$local_script"
        log_info "使用本地脚本: $local_script"
    else
        local tmp
        tmp="$(mktemp)"
        log_step "下载可审计脚本: $remote_url"
        if ! curl -fsSL --retry 3 "$remote_url" -o "$tmp"; then
            log_error "下载失败"
            rm -f "$tmp"
            return 1
        fi
        script_to_run="$tmp"
    fi

    bash "$script_to_run" "$QB_USER" "$QB_PASS" "$web_port" "$bt_port"
    local rc=$?
    [[ "$script_to_run" == /tmp/* || "$script_to_run" == /var/tmp/* ]] && rm -f "$script_to_run"

    if [[ $rc -eq 0 ]]; then
        registry_add "qbittorrent-${version}" "native" "/home/qbittorrent" "$web_port" "classic-compile"
        show_install_summary "qBittorrent ${version} 安装完成" \
            "http://$(get_server_ip_hint):${web_port}" \
            "/home/qbittorrent/.config/qBittorrent" \
            "$QB_USER"
        if [[ "$PTTOOLS_NONINTERACTIVE" != "1" ]] && confirm_yes "是否运行 PTBoost 刷流调优?"; then
            run_ptboost
        fi
        return 0
    fi
    log_error "qBittorrent ${version} 安装失败"
    return 1
}

install_qb438_classic() { run_local_or_remote_qb "4.3.8"; }
install_qb439_classic() { run_local_or_remote_qb "4.3.9"; }

show_qb_classic_menu() {
    echo -e "${WHITE}--- 经典 PT 编译（推荐刷流）---${NC}"
    echo -e "  1) qBittorrent 4.3.8 + libtorrent 1.2.19"
    echo -e "  2) qBittorrent 4.3.9 + libtorrent 1.2.x"
    echo -e "  0) 返回"
    local c
    read -r -p "请选择: " c
    case "$c" in
        1) install_qb438_classic ;;
        2) install_qb439_classic ;;
        *) return ;;
    esac
}

run_ptboost() {
    local root="${PTTOOLS_ROOT:-}"
    local boost="${root}/scripts/install/applications/ptboost.sh"
    if [[ -f "$boost" ]]; then
        bash "$boost"
    else
        local url="${GITHUB_RAW}/scripts/install/applications/ptboost.sh"
        bash <(curl -fsSL "$url")
    fi
}
