#!/bin/bash
# Declarative app catalog engine — loads catalog/apps/*.app and catalog/stacks/*.stack

declare -gA CAT_NAME=() CAT_CATEGORY=() CAT_YML=() CAT_PORT=() CAT_DEPS=() CAT_TAGS=() CAT_DESC=() CAT_TYPE=() CAT_DIR=()
declare -ga CAT_IDS=()
declare -gA STACK_NAME=() STACK_APPS=() STACK_DESC=()
declare -ga STACK_IDS=()

catalog_root() {
    if [[ -n "${PTTOOLS_ROOT:-}" && -d "${PTTOOLS_ROOT}/catalog" ]]; then
        echo "${PTTOOLS_ROOT}/catalog"
        return
    fi
    echo ""
}

# Parse one .app file into associative maps keyed by id
catalog_load_app_file() {
    local file="$1"
    local id name category yml port deps tags desc type dir
    id="$(basename "$file" .app)"
    name="$id"; category="misc"; yml="${id}.yml"; port="N/A"
    deps=""; tags=""; desc=""; type="docker"; dir="$id"

    local line key val
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
        key="${line%%=*}"
        val="${line#*=}"
        key="${key#"${key%%[![:space:]]*}"}"
        key="${key%"${key##*[![:space:]]}"}"
        case "$key" in
            id) id="$val" ;;
            name) name="$val" ;;
            category) category="$val" ;;
            yml) yml="$val" ;;
            port) port="$val" ;;
            deps) deps="$val" ;;
            tags) tags="$val" ;;
            desc) desc="$val" ;;
            type) type="$val" ;;
            dir) dir="$val" ;;
        esac
    done < "$file"

    CAT_IDS+=("$id")
    CAT_NAME[$id]="$name"
    CAT_CATEGORY[$id]="$category"
    CAT_YML[$id]="$yml"
    CAT_PORT[$id]="$port"
    CAT_DEPS[$id]="$deps"
    CAT_TAGS[$id]="$tags"
    CAT_DESC[$id]="$desc"
    CAT_TYPE[$id]="$type"
    CAT_DIR[$id]="$dir"
}

catalog_load_stack_file() {
    local file="$1"
    local id name apps desc
    id="$(basename "$file" .stack)"
    name="$id"; apps=""; desc=""
    local line key val
    while IFS= read -r line || [[ -n "$line" ]]; do
        line="${line%$'\r'}"
        [[ -z "$line" || "$line" =~ ^[[:space:]]*# ]] && continue
        key="${line%%=*}"
        val="${line#*=}"
        key="${key#"${key%%[![:space:]]*}"}"
        key="${key%"${key##*[![:space:]]}"}"
        case "$key" in
            id) id="$val" ;;
            name) name="$val" ;;
            apps) apps="$val" ;;
            desc) desc="$val" ;;
        esac
    done < "$file"
    STACK_IDS+=("$id")
    STACK_NAME[$id]="$name"
    STACK_APPS[$id]="$apps"
    STACK_DESC[$id]="$desc"
}

_catalog_clear_maps() {
    local k
    if ((${#CAT_NAME[@]})); then
        for k in "${!CAT_NAME[@]}"; do
            unset "CAT_NAME[$k]" "CAT_CATEGORY[$k]" "CAT_YML[$k]" "CAT_PORT[$k]"
            unset "CAT_DEPS[$k]" "CAT_TAGS[$k]" "CAT_DESC[$k]" "CAT_TYPE[$k]" "CAT_DIR[$k]"
        done
    fi
    if ((${#STACK_NAME[@]})); then
        for k in "${!STACK_NAME[@]}"; do
            unset "STACK_NAME[$k]" "STACK_APPS[$k]" "STACK_DESC[$k]"
        done
    fi
}

catalog_load() {
    CAT_IDS=()
    STACK_IDS=()
    _catalog_clear_maps

    local root
    root="$(catalog_root)"
    if [[ -z "$root" ]]; then
        # Remote mode: fetch catalog index then apps on demand
        catalog_load_remote || return 1
        return 0
    fi

    local f
    for f in "$root"/apps/*.app; do
        [[ -f "$f" ]] || continue
        catalog_load_app_file "$f"
    done
    for f in "$root"/stacks/*.stack; do
        [[ -f "$f" ]] || continue
        catalog_load_stack_file "$f"
    done

    if [[ ${#CAT_IDS[@]} -eq 0 ]]; then
        log_warn "应用目录为空"
        return 1
    fi
    log_message "Catalog loaded: ${#CAT_IDS[@]} apps, ${#STACK_IDS[@]} stacks"
    return 0
}

# When run via curl|bash, download a compact index + stack files
catalog_load_remote() {
    local tmpdir
    tmpdir="$(mktemp -d)"
    local idx="${GITHUB_RAW}/catalog/index.tsv"
    if ! curl -fsSL --retry 2 "$idx" -o "${tmpdir}/index.tsv" 2>>"$PTTOOLS_LOG_FILE"; then
        log_error "无法下载 catalog/index.tsv"
        rm -rf "$tmpdir"
        return 1
    fi
    # index.tsv: id|name|category|yml|port|deps|tags|type|dir|desc
    local line
    while IFS= read -r line || [[ -n "$line" ]]; do
        [[ -z "$line" || "$line" =~ ^# ]] && continue
        IFS='|' read -r id name category yml port deps tags type dir desc <<< "$line"
        CAT_IDS+=("$id")
        CAT_NAME[$id]="$name"
        CAT_CATEGORY[$id]="$category"
        CAT_YML[$id]="$yml"
        CAT_PORT[$id]="$port"
        CAT_DEPS[$id]="$deps"
        CAT_TAGS[$id]="$tags"
        CAT_TYPE[$id]="${type:-docker}"
        CAT_DIR[$id]="${dir:-$id}"
        CAT_DESC[$id]="$desc"
    done < "${tmpdir}/index.tsv"

    # stacks from remote index
    local sidx="${GITHUB_RAW}/catalog/stacks.tsv"
    if curl -fsSL --retry 2 "$sidx" -o "${tmpdir}/stacks.tsv" 2>>"$PTTOOLS_LOG_FILE"; then
        while IFS= read -r line || [[ -n "$line" ]]; do
            [[ -z "$line" || "$line" =~ ^# ]] && continue
            IFS='|' read -r id name apps desc <<< "$line"
            STACK_IDS+=("$id")
            STACK_NAME[$id]="$name"
            STACK_APPS[$id]="$apps"
            STACK_DESC[$id]="$desc"
        done < "${tmpdir}/stacks.tsv"
    fi
    rm -rf "$tmpdir"
    if [[ ${#CAT_IDS[@]} -eq 0 ]]; then
        log_error "远程 catalog/index.tsv 无有效条目"
        return 1
    fi
    log_message "Remote catalog: ${#CAT_IDS[@]} apps, ${#STACK_IDS[@]} stacks"
    return 0
}

# Validate catalog integrity (local repo); optional port/yml checks
catalog_validate() {
    local errors=0 warns=0
    catalog_load || { echo "FAIL: catalog_load"; return 1; }

    echo "== PTtools Catalog Validate =="
    echo "Apps: ${#CAT_IDS[@]}  Stacks: ${#STACK_IDS[@]}"
    echo

  # Duplicate host ports (docker only, numeric)
    declare -A _port_map=()
    local id p
    for id in "${CAT_IDS[@]}"; do
        [[ "${CAT_TYPE[$id]}" == "docker" ]] || continue
        p="${CAT_PORT[$id]}"
        [[ "$p" =~ ^[0-9]+$ ]] || continue
        if [[ -n "${_port_map[$p]:-}" ]]; then
            echo "WARN duplicate port :$p  →  ${_port_map[$p]}  AND  $id (${CAT_NAME[$id]})"
            warns=$((warns + 1))
        else
            _port_map[$p]="$id"
        fi
    done

    local root
    root="$(catalog_root)"
    local yml
    declare -A _yml_host_ports=()
    for id in "${CAT_IDS[@]}"; do
        [[ "${CAT_TYPE[$id]}" == "docker" ]] || continue
        yml="${CAT_YML[$id]}"
        [[ -z "$yml" ]] && { echo "ERR $id: missing yml"; errors=$((errors+1)); continue; }
        if [[ -n "$root" ]]; then
            local compose_path="${root}/../configs/docker-compose/${yml}"
            [[ -f "$compose_path" ]] || compose_path="${PTTOOLS_ROOT:-}/configs/docker-compose/${yml}"
            if [[ ! -f "$compose_path" ]]; then
                echo "ERR $id: compose missing configs/docker-compose/${yml}"
                errors=$((errors+1))
                continue
            fi

            # Cross-check declared port vs compose host ports (skip N/A or network_mode: host)
            local decl_port="${CAT_PORT[$id]}"
            local is_host_net=0
            grep -qE '^[[:space:]]*network_mode:[[:space:]]*host' "$compose_path" && is_host_net=1
            local host_ports
            host_ports="$(awk '
                /^[[:space:]]*ports:[[:space:]]*$/ { in_p=1; next }
                in_p && /^[[:space:]]*-[[:space:]]*/ {
                    s=$0; sub(/^[[:space:]]*-[[:space:]]*/, "", s); gsub(/["'\''[:space:]]/, "", s)
                    if (s ~ /^[0-9]+:/) { split(s, a, ":"); print a[1] }
                    next
                }
                in_p && /^[[:space:]]*[a-zA-Z_]+:/ { in_p=0 }
            ' "$compose_path" | sort -u)"

            if [[ "$decl_port" =~ ^[0-9]+$ && $is_host_net -eq 0 ]]; then
                if ! echo "$host_ports" | grep -qx "$decl_port"; then
                    echo "ERR $id: catalog port :${decl_port} does not match compose ${yml} host ports [$(echo "$host_ports" | tr '\n' ',' | sed 's/,$//')]"
                    errors=$((errors + 1))
                fi
            fi

            local hp
            for hp in $host_ports; do
                if [[ -n "${_yml_host_ports[$hp]:-}" && "${_yml_host_ports[$hp]}" != "$id" ]]; then
                    echo "ERR compose host port collision :${hp} → ${_yml_host_ports[$hp]} AND ${id}"
                    errors=$((errors + 1))
                else
                    _yml_host_ports[$hp]="$id"
                fi
            done
        fi
    done

    local sid a
    for sid in "${STACK_IDS[@]}"; do
        IFS=',' read -ra _apps <<< "${STACK_APPS[$sid]}"
        for a in "${_apps[@]}"; do
            a="${a#"${a%%[![:space:]]*}"}"
            a="${a%"${a##*[![:space:]]}"}"
            [[ -z "$a" ]] && continue
            if [[ -z "${CAT_NAME[$a]:-}" ]]; then
                echo "ERR stack ${sid}: unknown app id '$a'"
                errors=$((errors+1))
            fi
        done
    done

    # Orphan compose files (yml present, no catalog app referencing it)
    if [[ -n "$root" || -n "${PTTOOLS_ROOT:-}" ]]; then
        local compose_dir="${PTTOOLS_ROOT:-${root}/..}/configs/docker-compose"
        [[ -d "$compose_dir" ]] || compose_dir="$(cd "${root}/.." 2>/dev/null && pwd)/configs/docker-compose"
        if [[ -d "$compose_dir" ]]; then
            declare -A _yml_ref=()
            for id in "${CAT_IDS[@]}"; do
                [[ -n "${CAT_YML[$id]:-}" ]] && _yml_ref["${CAT_YML[$id]}"]=1
            done
            local yf bn
            for yf in "$compose_dir"/*.yml; do
                [[ -f "$yf" ]] || continue
                bn="$(basename "$yf")"
                if [[ -z "${_yml_ref[$bn]:-}" ]]; then
                    echo "WARN orphan compose: configs/docker-compose/${bn} (no .app)"
                    warns=$((warns + 1))
                fi
            done
        fi
    fi

    echo
    echo "Errors: $errors  Warnings: $warns"
    [[ $errors -eq 0 ]]
}

catalog_list_by_category() {
    local cat="$1"
    local id
    for id in "${CAT_IDS[@]}"; do
        [[ "${CAT_CATEGORY[$id]}" == "$cat" ]] && echo "$id"
    done
}

catalog_categories() {
    local id
    local -A seen=()
    for id in "${CAT_IDS[@]}"; do
        local c="${CAT_CATEGORY[$id]}"
        [[ -n "${seen[$c]:-}" ]] && continue
        seen[$c]=1
        echo "$c"
    done
}

catalog_get() {
    # prints: name|dir|yml|port|type|deps|tags|desc
    local id="$1"
    echo "${CAT_NAME[$id]}|${CAT_DIR[$id]}|${CAT_YML[$id]}|${CAT_PORT[$id]}|${CAT_TYPE[$id]}|${CAT_DEPS[$id]}|${CAT_TAGS[$id]}|${CAT_DESC[$id]}"
}

catalog_install_app() {
    local id="$1"
    [[ -n "${CAT_NAME[$id]:-}" ]] || { log_error "未知应用: $id"; return 1; }
    local type="${CAT_TYPE[$id]}"
    case "$type" in
        docker)
            local deps="${CAT_DEPS[$id]}"
            if [[ -n "$deps" ]]; then
                local d
                IFS=',' read -ra _deps <<< "$deps"
                for d in "${_deps[@]}"; do
                    d="$(echo "$d" | xargs)"
                    [[ -z "$d" ]] && continue
                    if ! registry_has "$d" && ! docker ps --format '{{.Names}}' 2>/dev/null | grep -q "$d"; then
                        log_warn "依赖建议安装: $d (${CAT_NAME[$d]:-$d})"
                    fi
                done
            fi
            # Port conflict check
            if declare -f port_check_available >/dev/null 2>&1; then
                local p="${CAT_PORT[$id]}"
                if [[ "$p" != "N/A" && -n "$p" ]]; then
                    port_check_available "$p" || {
                        if ! confirm_yes "端口 $p 可能占用，仍继续?"; then return 1; fi
                    }
                fi
            fi
            install_compose_app "${CAT_NAME[$id]}" "${CAT_DIR[$id]}" "${CAT_YML[$id]}" "${CAT_PORT[$id]}"
            ;;
        native_qb_classic)
            case "$id" in
                qb438) install_qb438_classic ;;
                qb439) install_qb439_classic ;;
                *) log_error "未知原生 QB: $id"; return 1 ;;
            esac
            ;;
        native_redirect)
            log_info "请从 QB 安装中心安装: ${CAT_NAME[$id]}"
            ;;
        *)
            log_error "不支持的类型: $type"
            return 1
            ;;
    esac
}

catalog_install_stack() {
    local sid="$1"
    [[ -n "${STACK_NAME[$sid]:-}" ]] || { log_error "未知套餐: $sid"; return 1; }
    echo -e "${CYAN}安装套餐: ${STACK_NAME[$sid]}${NC}"
    echo -e "${GRAY}${STACK_DESC[$sid]}${NC}"
    local apps="${STACK_APPS[$sid]}"
    local a
    IFS=',' read -ra _apps <<< "$apps"
    local ok=0 fail=0
    for a in "${_apps[@]}"; do
        a="$(echo "$a" | xargs)"
        [[ -z "$a" ]] && continue
        echo
        if catalog_install_app "$a"; then ok=$((ok+1)); else fail=$((fail+1)); fi
    done
    echo -e "${GREEN}套餐完成 成功=${ok} 失败=${fail}${NC}"
}

# Build index.tsv from local .app files (for maintainers / CI)
catalog_export_index() {
    local root
    root="$(catalog_root)"
    [[ -n "$root" ]] || return 1
    local out="${root}/index.tsv"
    {
        echo "# id|name|category|yml|port|deps|tags|type|dir|desc"
        local id
        for id in "${CAT_IDS[@]}"; do
            echo "${id}|${CAT_NAME[$id]}|${CAT_CATEGORY[$id]}|${CAT_YML[$id]}|${CAT_PORT[$id]}|${CAT_DEPS[$id]}|${CAT_TAGS[$id]}|${CAT_TYPE[$id]}|${CAT_DIR[$id]}|${CAT_DESC[$id]}"
        done
    } > "$out"
    local sout="${root}/stacks.tsv"
    {
        echo "# id|name|apps|desc"
        local sid
        for sid in "${STACK_IDS[@]}"; do
            echo "${sid}|${STACK_NAME[$sid]}|${STACK_APPS[$sid]}|${STACK_DESC[$sid]}"
        done
    } > "$sout"
    log_info "已导出 $out 与 $sout"
}
