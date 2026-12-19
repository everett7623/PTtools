#!/bin/bash
# Self-update PTtools from GitHub

selfupdate_check() {
    local remote_ver
    remote_ver="$(curl -fsSL -H 'Cache-Control: no-cache' --connect-timeout 8 "${GITHUB_RAW}/VERSION?t=$(date +%s)" 2>/dev/null | tr -d '\r' | head -1)"
    if [[ -z "$remote_ver" ]]; then
        log_warn "无法获取远程版本"
        return 1
    fi
    local local_ver="${PTTOOLS_VERSION#v}"
    remote_ver="${remote_ver#v}"
    echo -e "  本地: ${WHITE}${PTTOOLS_VERSION}${NC}  远程: ${WHITE}v${remote_ver}${NC}"
    if [[ "$local_ver" == "$remote_ver" ]]; then
        log_info "已是最新"
        return 2
    fi
    log_info "发现新版本 v${remote_ver}"
    return 0
}

selfupdate_run() {
    ui_box_title "自更新 · Self Update"
    selfupdate_check
    local st=$?
    [[ $st -eq 2 ]] && return 0
    [[ $st -eq 1 ]] && return 1

    if [[ -n "${PTTOOLS_ROOT:-}" && -d "${PTTOOLS_ROOT}/.git" ]]; then
        echo -e "  检测到 git 仓库，将执行 ${WHITE}git pull${NC}"
        if ! confirm_yes "拉取最新代码?"; then return 1; fi
        (cd "$PTTOOLS_ROOT" && git pull --ff-only) || {
            log_error "git pull 失败"
            return 1
        }
        log_info "更新完成！"
        if [[ "${PTTOOLS_NONINTERACTIVE:-0}" != "1" && -t 0 && -f "${PTTOOLS_ROOT}/pttools.sh" ]]; then
            log_info "正在重载新版本 PTtools..."
            exec bash "${PTTOOLS_ROOT}/pttools.sh"
        fi
        log_info "请重新运行 pttools.sh 以启用新版本"
        return 0
    fi

    echo -e "  检测到非 git / 一键管道模式"
    if [[ "${PTTOOLS_NONINTERACTIVE:-0}" != "1" && -t 0 ]]; then
        if confirm_yes "立即拉取并切换到最新版本?"; then
            local url="${GITHUB_RAW}/pttools.sh?t=$(date +%s)"
            log_info "正在启动新版本 PTtools..."
            exec bash <(curl -fsSL -H 'Cache-Control: no-cache' "$url")
        fi
    fi

    echo -e "  也可手动执行一键命令获取最新入口脚本："
    echo -e "  ${WHITE}bash <(wget -qO- \"${GITHUB_RAW}/pttools.sh?t=\$(date +%s)\")${NC}"
}
