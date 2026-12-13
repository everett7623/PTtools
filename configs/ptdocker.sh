#!/bin/bash
# Compatibility shim — v3 uses modules/catalog_browser.sh
# Old entry points still work when invoked as: bash ptdocker.sh DOCKER DOWNLOADS LOG GITHUB_RAW

DOCKER_DIR="${1:-/opt/docker}"
DOWNLOADS_DIR="${2:-/opt/downloads}"
LOG_DIR="${3:-/opt/logs/pttools}"
GITHUB_RAW="${4:-https://raw.githubusercontent.com/everett7623/PTtools/main}"
export DOCKER_DIR DOWNLOADS_DIR LOG_DIR GITHUB_RAW

# Resolve repo root
_ROOT=""
_src="${BASH_SOURCE[0]:-$0}"
if [[ "$_src" != /dev/fd/* && "$_src" != /proc/self/fd/* ]]; then
    _ROOT="$(cd "$(dirname "$_src")/.." && pwd)"
fi
PTTOOLS_ROOT="${PTTOOLS_ROOT:-$_ROOT}"
export PTTOOLS_ROOT

_load() {
    local rel="$1"
    if [[ -n "$PTTOOLS_ROOT" && -f "${PTTOOLS_ROOT}/${rel}" ]]; then
        # shellcheck disable=SC1090
        source "${PTTOOLS_ROOT}/${rel}"
        return
    fi
    # shellcheck disable=SC1090
    source <(curl -fsSL "${GITHUB_RAW}/${rel}")
}

_load "lib/common.sh"
_load "lib/registry.sh"
_load "lib/ui.sh"
_load "lib/ports.sh"
_load "lib/catalog.sh"
_load "scripts/install/docker/docker_install.sh"
_load "modules/catalog_browser.sh"

catalog_browser_menu
