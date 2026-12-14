#!/bin/bash
# Network optimization wrapper — full VPS optimize covers sysctl + BBR
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
exec bash "${SCRIPT_DIR}/vps_optimize.sh" "$@"
