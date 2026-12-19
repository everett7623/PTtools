#!/bin/bash
# Catalog-driven app browser (replaces hard-coded ptdocker menus)

_category_label() {
    case "$1" in
        download) echo "下载客户端" ;;
        automation) echo "PT / 自动化" ;;
        media) echo "媒体服务器" ;;
        network) echo "网络与文件" ;;
        system) echo "系统工具" ;;
        pt) echo "PT 专区" ;;
        *) echo "$1" ;;
    esac
}

catalog_browser_menu() {
    catalog_load || { log_error "目录加载失败"; return 1; }
    ensure_docker_installed || return 1

    while true; do
        clear
        ui_box_title "应用目录 · Catalog (${#CAT_IDS[@]} apps)"
        local cats
        mapfile -t cats < <(catalog_categories)
        local i=1
        local -a cat_map=()
        local c
        for c in "${cats[@]}"; do
            local count=0 id
            for id in "${CAT_IDS[@]}"; do
                [[ "${CAT_CATEGORY[$id]}" == "$c" ]] && count=$((count + 1))
            done
            echo -e "  ${WHITE}${i}.${NC} $(_category_label "$c")  ${GRAY}(${count})${NC}"
            cat_map+=("$c")
            i=$((i + 1))
        done
        echo
        echo -e "  ${WHITE}s.${NC} 安装套餐 / Stacks  ${GRAY}(${#STACK_IDS[@]})${NC}"
        echo -e "  ${WHITE}f.${NC} 按关键字搜索"
        echo -e "  ${WHITE}t.${NC} 热门标签 (popular)"
        echo -e "  ${WHITE}0.${NC} 返回"
        echo
        local choice
        read -r -p "选择: " choice
        case "$choice" in
            0) return 0 ;;
            s|S) catalog_browser_stacks ;;
            f|F) catalog_browser_search ;;
            t|T) catalog_browser_tag popular ;;
            *)
                if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#cat_map[@]} )); then
                    catalog_browser_category "${cat_map[$((choice-1))]}"
                fi
                ;;
        esac
    done
}

catalog_browser_category() {
    local cat="$1"
    while true; do
        clear
        ui_box_title "$(_category_label "$cat")"
        local -a ids=()
        local id
        for id in "${CAT_IDS[@]}"; do
            [[ "${CAT_CATEGORY[$id]}" == "$cat" ]] || continue
            ids+=("$id")
        done
        local n=1
        for id in "${ids[@]}"; do
            local mark=""
            registry_has "${CAT_DIR[$id]}" 2>/dev/null && mark="${GREEN}●${NC} " || mark="  "
            printf "  %b%2d. %-28s ${GRAY}:%s${NC}  %s\n" "$mark" "$n" "${CAT_NAME[$id]}" "${CAT_PORT[$id]}" "${CAT_DESC[$id]}"
            n=$((n + 1))
        done
        echo
        echo -e "  ${GRAY}输入序号安装（可多选空格分隔），0 返回${NC}"
        local sel
        read -r -p "> " sel
        [[ "$sel" == "0" || -z "$sel" ]] && return
        local x
        for x in $sel; do
            if [[ "$x" =~ ^[0-9]+$ ]] && (( x >= 1 && x < n )); then
                catalog_install_app "${ids[$((x-1))]}"
            fi
        done
        press_any_key
    done
}

catalog_browser_stacks() {
    clear
    ui_box_title "套餐 Stacks"
    local i=1 sid
    local -a smap=()
    for sid in "${STACK_IDS[@]}"; do
        echo -e "  ${WHITE}${i}.${NC} ${STACK_NAME[$sid]}"
        echo -e "     ${GRAY}${STACK_DESC[$sid]}${NC}"
        echo -e "     ${GRAY}${STACK_APPS[$sid]}${NC}"
        smap+=("$sid")
        i=$((i + 1))
        echo
    done
    echo -e "  0. 返回"
    local c
    read -r -p "选择套餐: " c
    [[ "$c" == "0" || -z "$c" ]] && return
    if [[ "$c" =~ ^[0-9]+$ ]] && (( c >= 1 && c <= ${#smap[@]} )); then
        confirm_yes "确认安装 ${STACK_NAME[${smap[$((c-1))]}]} ?" || return
        catalog_install_stack "${smap[$((c-1))]}"
        press_any_key
    fi
}

catalog_browser_search() {
    local q
    read -r -p "关键字: " q
    [[ -z "$q" ]] && return
    clear
    ui_box_title "搜索: $q"
    local id n=0
    local -a hits=()
    for id in "${CAT_IDS[@]}"; do
        if echo "${id} ${CAT_NAME[$id]} ${CAT_TAGS[$id]} ${CAT_DESC[$id]}" | grep -qiF -- "$q"; then
            n=$((n + 1))
            hits+=("$id")
            printf "  %2d. %-28s %s\n" "$n" "${CAT_NAME[$id]}" "${CAT_DESC[$id]}"
        fi
    done
    (( n == 0 )) && { echo "无结果"; press_any_key; return; }
    local sel
    read -r -p "安装序号 (0取消): " sel
    [[ "$sel" == "0" || -z "$sel" ]] && return
    if [[ "$sel" =~ ^[0-9]+$ ]] && (( sel >= 1 && sel <= n )); then
        catalog_install_app "${hits[$((sel-1))]}"
        press_any_key
    fi
}

catalog_browser_tag() {
    local tag="$1"
    clear
    ui_box_title "标签: $tag"
    local id n=0
    local -a hits=()
    for id in "${CAT_IDS[@]}"; do
        [[ ",${CAT_TAGS[$id]}," == *",${tag},"* ]] || continue
        n=$((n + 1))
        hits+=("$id")
        printf "  %2d. %-28s %s\n" "$n" "${CAT_NAME[$id]}" "${CAT_DESC[$id]}"
    done
    local sel
    read -r -p "安装序号 (可多选，0返回): " sel
    [[ "$sel" == "0" || -z "$sel" ]] && return
    local x
    for x in $sel; do
        if [[ "$x" =~ ^[0-9]+$ ]] && (( x >= 1 && x <= n )); then
            catalog_install_app "${hits[$((x-1))]}"
        fi
    done
    press_any_key
}
