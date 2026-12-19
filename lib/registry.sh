#!/bin/bash
# PTtools install registry — tracks installed apps in /etc/pttools/installed.list
# Format: name|type|path|port|installed_at|extra

registry_init() {
    local reg="${PTTOOLS_INSTALLED:-/etc/pttools/installed.list}"
    mkdir -p "$(dirname "$reg")" 2>/dev/null || return 1
    touch "$reg" 2>/dev/null || return 1
}

registry_add() {
    local name="$1"
    local type="$2"
    local path="${3:-}"
    local port="${4:-}"
    local extra="${5:-}"
    registry_init || return 1
    # Remove previous entry for same name+type (exact literal field match)
    if [[ -f "$PTTOOLS_INSTALLED" ]]; then
        awk -F'|' -v n="$name" -v t="$type" '!($1 == n && $2 == t)' "$PTTOOLS_INSTALLED" > "${PTTOOLS_INSTALLED}.tmp" 2>/dev/null || true
        mv -f "${PTTOOLS_INSTALLED}.tmp" "$PTTOOLS_INSTALLED"
    fi
    echo "${name}|${type}|${path}|${port}|$(date -Iseconds)|${extra}" >> "$PTTOOLS_INSTALLED"
    log_message "Registry add: ${name}|${type}|${path}|${port}"
}

registry_remove() {
    local name="$1"
    local type="${2:-}"
    registry_init || return 1
    if [[ -n "$type" ]]; then
        awk -F'|' -v n="$name" -v t="$type" '!($1 == n && $2 == t)' "$PTTOOLS_INSTALLED" > "${PTTOOLS_INSTALLED}.tmp" 2>/dev/null || true
    else
        awk -F'|' -v n="$name" '$1 != n' "$PTTOOLS_INSTALLED" > "${PTTOOLS_INSTALLED}.tmp" 2>/dev/null || true
    fi
    mv -f "${PTTOOLS_INSTALLED}.tmp" "$PTTOOLS_INSTALLED"
}

registry_list() {
    local reg="${PTTOOLS_INSTALLED:-/etc/pttools/installed.list}"
    if [[ ! -f "$reg" || ! -s "$reg" ]]; then
        echo "(无登记记录)"
        return 0
    fi
    printf "%-20s %-10s %-40s %-8s %s\n" "NAME" "TYPE" "PATH" "PORT" "INSTALLED_AT"
    while IFS='|' read -r name type path port ts extra; do
        [[ -z "$name" ]] && continue
        printf "%-20s %-10s %-40s %-8s %s\n" "$name" "$type" "$path" "$port" "$ts"
    done < "$reg"
}

registry_has() {
    local name="$1"
    local reg="${PTTOOLS_INSTALLED:-/etc/pttools/installed.list}"
    [[ -f "$reg" ]] || return 1
    awk -F'|' -v n="$name" '$1 == n { found=1; exit } END { exit !found }' "$reg" 2>/dev/null
}
