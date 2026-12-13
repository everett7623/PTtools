#!/bin/bash
# Compatibility shim — real logic in scripts/install/docker/docker_install.sh
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck disable=SC1091
source "${SCRIPT_DIR}/docker/docker_install.sh"
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    ensure_docker_installed
fi
