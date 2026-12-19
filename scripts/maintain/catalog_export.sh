#!/bin/bash
# Maintainer: export catalog/index.tsv + stacks.tsv from local .app/.stack files
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${SCRIPT_DIR}/../.." && pwd)"
export PTTOOLS_ROOT="$ROOT"
export GITHUB_RAW="${GITHUB_RAW:-https://raw.githubusercontent.com/everett7623/PTtools/main}"
export LOG_DIR="${LOG_DIR:-/tmp/pttools-export}"
export PTTOOLS_LOG_FILE="${LOG_DIR}/export.log"

# shellcheck disable=SC1091
source "${ROOT}/lib/common.sh"
# shellcheck disable=SC1091
source "${ROOT}/lib/catalog.sh"

mkdir -p "$LOG_DIR"
catalog_load || exit 1
catalog_export_index

if catalog_validate; then
    echo "Catalog export OK + validate passed"
else
    echo "Catalog exported but validate reported issues" >&2
    exit 1
fi