#!/bin/bash
# Uninstall Module for PTtools
# Handles removal of PT tools and system cleanup

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
UNINSTALL_MODE="${1:-selective}"
TARGET_APP="${2:-}"
DOCKER_PATH="${DOCKER_DIR:-${DOCKER_PATH:-/opt/docker}}"
LOG_DIR="${LOG_DIR:-/opt/logs/pttools}"
PTTOOLS_INSTALLED="${PTTOOLS_INSTALLED:-/etc/pttools/installed.list}"

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

log_info()  { echo -e "${GREEN}[UNINSTALL]${NC} $*"; }
log_warn()  { echo -e "${YELLOW}[UNINSTALL]${NC} $*"; }
log_error() { echo -e "${RED}[UNINSTALL]${NC} $*"; }

# Danger confirmation — cannot be bypassed by --yes; non-interactive requires PTTOOLS_CONFIRM_DANGER=yes
uninstall_confirm_danger() {
    local prompt="${1:-This is a destructive operation. Type yes to continue}"
    if [[ "${PTTOOLS_NONINTERACTIVE:-0}" == "1" || ! -t 0 ]]; then
        if [[ "${PTTOOLS_CONFIRM_DANGER:-}" == "yes" ]]; then
            return 0
        fi
        log_error "Destructive operation blocked: set PTTOOLS_CONFIRM_DANGER=yes"
        return 1
    fi
    local ans=""
    read -r -p "$(echo -e "${RED}${prompt}: ${NC}")" ans
    [[ "$ans" == "yes" ]]
}

# List installed applications
list_installed_apps() {
    if [[ -f "$PTTOOLS_INSTALLED" && -s "$PTTOOLS_INSTALLED" ]]; then
        cut -d'|' -f1 "$PTTOOLS_INSTALLED" | awk 'NF' | sort -u
    elif command -v docker &>/dev/null; then
        docker ps -a --format '{{.Names}}' 2>/dev/null || true
    fi
}

# Resolve container name from compose file if present
resolve_container_name() {
    local app_name="$1"
    local app_dir="${DOCKER_PATH}/${app_name}"
    if [[ -d "$app_dir" ]]; then
        local yml
        yml="$(find "$app_dir" -maxdepth 1 -name '*.yml' 2>/dev/null | head -1 || true)"
        if [[ -n "$yml" ]]; then
            local cn
            cn="$(grep -E '^[[:space:]]*container_name:' "$yml" | head -1 | awk '{print $2}' | tr -d '"' | tr -d "'" || true)"
            if [[ -n "$cn" ]]; then
                echo "$cn"
                return
            fi
        fi
    fi
    echo "$app_name"
}

# Stop and remove container (exact name match)
stop_and_remove_container() {
    local container_name="$1"
    command -v docker &>/dev/null || return 0

    if docker ps -a --format '{{.Names}}' 2>/dev/null | grep -qxF "$container_name"; then
        log_info "Stopping container: $container_name"
        docker stop "$container_name" 2>/dev/null || true
        docker rm "$container_name" 2>/dev/null || true
        log_info "Container $container_name removed"
    else
        log_warn "Container $container_name not found"
    fi
}

# Remove application data (only inside DOCKER_PATH)
remove_app_data() {
    local app_name="$1"
    local data_path="${DOCKER_PATH}/${app_name}"

    if [[ -d "$data_path" ]]; then
        log_warn "Application data directory: $data_path"
        if uninstall_confirm_danger "Delete all data under ${data_path}? Type yes"; then
            rm -rf "$data_path"
            log_info "Application data removed"
        else
            log_info "Application data preserved"
        fi
    fi
}

# Update installation registry safely (exact literal match on column 1)
update_registry() {
    local app_name="$1"
    if [[ -f "$PTTOOLS_INSTALLED" ]]; then
        awk -F'|' -v n="$app_name" '$1 != n' "$PTTOOLS_INSTALLED" > "${PTTOOLS_INSTALLED}.tmp" || true
        mv -f "${PTTOOLS_INSTALLED}.tmp" "$PTTOOLS_INSTALLED"
    fi
}

# Uninstall specific application
uninstall_application() {
    local app_name="$1"
    log_info "Uninstalling $app_name..."

    local cname
    cname="$(resolve_container_name "$app_name")"
    stop_and_remove_container "$cname"
    if [[ "$cname" != "$app_name" ]]; then
        stop_and_remove_container "$app_name"
    fi

    remove_app_data "$app_name"
    update_registry "$app_name"

    log_info "$app_name uninstalled successfully"
}

# Selective uninstall (supports optional direct app name as $1)
selective_uninstall() {
    local direct_app="${1:-}"
    if [[ -n "$direct_app" ]]; then
        uninstall_application "$direct_app"
        return 0
    fi

    log_info "Starting selective uninstall..."
    local -a apps=()
    mapfile -t apps < <(list_installed_apps)

    if [[ ${#apps[@]} -eq 0 ]]; then
        log_warn "No PT tools found to uninstall"
        return 0
    fi

    echo "Installed applications:"
    local i
    for i in "${!apps[@]}"; do
        echo "$((i+1)). ${apps[i]}"
    done
    echo "0. Cancel"

    local choice=""
    read -r -p "Select application to uninstall [0-${#apps[@]}]: " choice

    if [[ "$choice" == "0" || -z "$choice" ]]; then
        log_info "Uninstall cancelled"
        return 0
    fi

    if [[ "$choice" =~ ^[0-9]+$ ]] && (( choice >= 1 && choice <= ${#apps[@]} )); then
        local selected_app="${apps[$((choice-1))]}"
        uninstall_application "$selected_app"
    else
        log_error "Invalid selection: $choice"
        return 1
    fi
}

# Remove all PTtools-registered Docker apps
remove_all_pt_tools() {
    if ! uninstall_confirm_danger "Will stop and remove all PTtools-managed containers. Type yes"; then
        log_warn "Cancelled"
        return 1
    fi

    log_warn "Removing PTtools-managed containers..."
    local -a apps=()
    if [[ -f "$PTTOOLS_INSTALLED" && -s "$PTTOOLS_INSTALLED" ]]; then
        mapfile -t apps < <(awk -F'|' '$2 == "docker" {print $1}' "$PTTOOLS_INSTALLED" | sort -u)
    fi

    if [[ ${#apps[@]} -eq 0 ]]; then
        apps=("qbittorrent" "qbittorrent-4.6.7" "qbittorrent-latest" "transmission" "emby" "iyuuplus" "moviepilot" "vertex" "nastools" "filebrowser" "metatube" "byte-muse")
    fi

    local app cname
    for app in "${apps[@]}"; do
        cname="$(resolve_container_name "$app")"
        stop_and_remove_container "$cname"
        if [[ "$cname" != "$app" ]]; then
            stop_and_remove_container "$app"
        fi
        update_registry "$app"
    done

    log_info "PTtools containers removed"
}

# Remove entire Docker environment (ALL containers/images/volumes on host)
remove_docker_environment() {
    if ! uninstall_confirm_danger "DANGER: This will DELETE ALL Docker containers, images, volumes, and networks on this host! Type yes"; then
        log_warn "Cancelled"
        return 1
    fi

    command -v docker &>/dev/null || { log_warn "Docker not installed"; return 0; }

    local cids iids
    cids="$(docker ps -aq 2>/dev/null || true)"
    if [[ -n "$cids" ]]; then
        log_info "Stopping and removing all containers..."
        # shellcheck disable=SC2086
        docker stop $cids 2>/dev/null || true
        # shellcheck disable=SC2086
        docker rm $cids 2>/dev/null || true
    fi

    iids="$(docker images -q 2>/dev/null || true)"
    if [[ -n "$iids" ]]; then
        log_info "Removing all images..."
        # shellcheck disable=SC2086
        docker rmi -f $iids 2>/dev/null || true
    fi

    docker volume prune -f 2>/dev/null || true
    docker network prune -f 2>/dev/null || true

    log_info "Docker environment cleaned"
}

# Complete system cleanup
complete_cleanup() {
    if ! uninstall_confirm_danger "DANGER: Complete cleanup removes PTtools apps, ${DOCKER_PATH}, /etc/pttools, ${LOG_DIR}, and reverts sysctl optimizations! Type yes"; then
        log_warn "Cancelled"
        return 1
    fi

    log_warn "Starting complete PTtools cleanup..."

    # Already confirmed above — propagate to sub-steps only for this run
    PTTOOLS_CONFIRM_DANGER=yes PTTOOLS_NONINTERACTIVE=1 remove_all_pt_tools || true

    log_info "Removing PTtools directories..."
    rm -rf "$DOCKER_PATH"
    rm -rf /etc/pttools
    rm -rf "$LOG_DIR"

    log_info "Reverting system optimizations..."
    local opt_script="${SCRIPT_DIR}/../optimize/vps_optimize.sh"
    if [[ -f "$opt_script" ]]; then
        bash "$opt_script" revert
    else
        rm -f /etc/sysctl.d/99-pt-*
        rm -f /etc/security/limits.d/99-pt-*
        rm -f /etc/systemd/system.conf.d/99-pt-*
        rm -f /etc/systemd/user.conf.d/99-pt-*
        rm -f /etc/modules-load.d/bbr.conf
        sysctl -e --system >/dev/null 2>&1 || true
        command -v systemctl &>/dev/null && systemctl daemon-reload || true
    fi

    log_info "Complete system cleanup finished"
}

# Clean orphaned Docker resources
clean_orphaned_data() {
    command -v docker &>/dev/null || return 0
    if ! uninstall_confirm_danger "Prune unused Docker images, volumes, and build cache? Type yes"; then
        log_info "Skipped Docker prune"
        return 0
    fi
    log_info "Cleaning orphaned Docker data..."
    docker system prune -af --volumes 2>/dev/null || true
    docker network prune -f 2>/dev/null || true
    docker builder prune -af 2>/dev/null || true
    log_info "Orphaned data cleaned"
}

main() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root"
        exit 1
    fi

    case "$UNINSTALL_MODE" in
        selective)
            selective_uninstall "$TARGET_APP"
            ;;
        all)
            remove_all_pt_tools
            clean_orphaned_data
            ;;
        docker)
            remove_docker_environment
            ;;
        complete|full)
            complete_cleanup
            ;;
        *)
            log_error "Unknown uninstall mode: $UNINSTALL_MODE (valid: selective|all|docker|complete|full)"
            exit 1
            ;;
    esac

    log_info "Uninstall process completed"
}

main
