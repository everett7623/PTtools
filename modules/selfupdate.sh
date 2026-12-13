#!/bin/bash
# Self-update PTtools from GitHub

selfupdate_check() {
    local remote_ver
    remote_ver="$(curl -fsSL --connect-timeout 8 "${GITHUB_RAW}/VERSION" 2>/dev/null | tr -d '\r' | head -1)"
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
        log_info "更新完成，请重新运行 pttools.sh"
        return 0
    fi

    echo -e "  管道/非 git 模式：请重新执行一键命令获取最新入口脚本："
    echo -e "  ${WHITE}bash <(wget -qO- ${GITHUB_RAW}/pttools.sh)${NC}"
    echo -e "  模块会在下次运行时按需从 raw 拉取。"
}
