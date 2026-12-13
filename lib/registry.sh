#!/bin/bash
# PTtools install registry — tracks installed apps in /etc/pttools/installed.list
# Format: name|type|path|port|installed_at|extra

registry_init() {
    mkdir -p "$(dirname "${PTTOOLS_INSTALLED:-/etc/pttools/installed.list}")"
    touch "${PTTOOLS_INSTALLED:-/etc/pttools/installed.list}"
}

registry_add() {
    local name="$1"
    local type="$2"
    local path="${3:-}"
    local port="${4:-}"
    local extra="${5:-}"
    registry_init
    # Remove previous entry for same name+type
    if [[ -f "$PTTOOLS_INSTALLED" ]]; then
        grep -v "^${name}|${type}|" "$PTTOOLS_INSTALLED" > "${PTTOOLS_INSTALLED}.tmp" 2>/dev/null || true
        mv -f "${PTTOOLS_INSTALLED}.tmp" "$PTTOOLS_INSTALLED"
    fi
    echo "${name}|${type}|${path}|${port}|$(date -Iseconds)|${extra}" >> "$PTTOOLS_INSTALLED"
    log_message "Registry add: ${name}|${type}|${path}|${port}"
}

registry_remove() {
    local name="$1"
    local type="${2:-}"
    registry_init
    if [[ -n "$type" ]]; then
        grep -v "^${name}|${type}|" "$PTTOOLS_INSTALLED" > "${PTTOOLS_INSTALLED}.tmp" 2>/dev/null || true
    else
        grep -v "^${name}|" "$PTTOOLS_INSTALLED" > "${PTTOOLS_INSTALLED}.tmp" 2>/dev/null || true
    fi
    mv -f "${PTTOOLS_INSTALLED}.tmp" "$PTTOOLS_INSTALLED"
}

registry_list() {
    registry_init
    if [[ ! -s "$PTTOOLS_INSTALLED" ]]; then
        echo "(无登记记录)"
        return
    fi
    printf "%-20s %-10s %-40s %-8s %s\n" "NAME" "TYPE" "PATH" "PORT" "INSTALLED_AT"
    while IFS='|' read -r name type path port ts extra; do
        [[ -z "$name" ]] && continue
        printf "%-20s %-10s %-40s %-8s %s\n" "$name" "$type" "$path" "$port" "$ts"
    done < "$PTTOOLS_INSTALLED"
}

registry_has() {
    local name="$1"
    registry_init
    grep -q "^${name}|" "$PTTOOLS_INSTALLED" 2>/dev/null
}
