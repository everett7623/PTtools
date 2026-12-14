#!/bin/bash
# Single-app uninstall wrapper
set -euo pipefail
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="${1:-}"
if [[ -z "$APP_NAME" ]]; then
    echo "Usage: $0 <app_name>"
    exit 1
fi
exec bash "${SCRIPT_DIR}/uninstall.sh" selective "$APP_NAME"
