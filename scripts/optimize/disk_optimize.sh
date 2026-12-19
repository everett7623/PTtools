#!/bin/bash
# Disk optimization wrapper — full VPS optimize covers disk I/O + swap
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec bash "${SCRIPT_DIR}/vps_optimize.sh" "$@"
