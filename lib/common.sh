#!/bin/bash
# PTtools common library — colors, logging, checks, helpers
# shellcheck disable=SC2034

: "${PTTOOLS_VERSION:=v3.1.1}"
: "${DOCKER_DIR:=/opt/docker}"
: "${DOWNLOADS_DIR:=/opt/downloads}"
: "${LOG_DIR:=/opt/logs/pttools}"
: "${GITHUB_RAW:=https://raw.githubusercontent.com/everett7623/PTtools/main}"
: "${PTTOOLS_ETC:=/etc/pttools}"
: "${PTTOOLS_CONFIG:=${PTTOOLS_ETC}/config.env}"
: "${PTTOOLS_INSTALLED:=${PTTOOLS_ETC}/installed.list}"
: "${PTTOOLS_BACKUP_ROOT:=${PTTOOLS_ETC}/backups}"
: "${PTTOOLS_NONINTERACTIVE:=0}"
: "${PTTOOLS_ASSUME_YES:=0}"
: "${PUID:=1000}"
: "${PGID:=1000}"
: "${TZ:=Asia/Shanghai}"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
GRAY='\033[0;90m'
NC='\033[0m'

PTTOOLS_LOG_FILE="${LOG_DIR}/pttools.log"

pt_resolve_root() {
    local src="${BASH_SOURCE[1]:-${BASH_SOURCE[0]}}"
    if [[ -n "${PTTOOLS_ROOT:-}" && -d "$PTTOOLS_ROOT" ]]; then
        echo "$PTTOOLS_ROOT"
        return
    fi
    # When run via bash <(curl...), BASH_SOURCE may be /dev/fd/N — fall back to download
    if [[ "$src" == /dev/fd/* || "$src" == /proc/self/fd/* ]]; then
        echo ""
        return
    fi
    local dir
    dir="$(cd "$(dirname "$src")" && pwd)"
    # If sourced from lib/, go up one
    if [[ "$(basename "$dir")" == "lib" ]]; then
        dir="$(cd "$dir/.." && pwd)"
    fi
    echo "$dir"
}

log_message() {
    mkdir -p "$LOG_DIR" &>/dev/null || return 0
    [[ -d "$LOG_DIR" && -w "$LOG_DIR" ]] || return 0
    local timestamp
    timestamp="$(date +"%Y-%m-%d %H:%M:%S")"
    # Strip ANSI for cleaner log files
    local clean
    clean="$(echo -e "$1" | sed -r 's/\x1B\[[0-9;]*[mGK]//g')"
    echo "[$timestamp] $clean" >> "$PTTOOLS_LOG_FILE" 2>/dev/null || true
}

log_info()  { echo -e "${GREEN}[INFO]${NC} $1"; log_message "INFO: $1"; }
log_warn()  { echo -e "${YELLOW}[WARN]${NC} $1"; log_message "WARN: $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; log_message "ERROR: $1"; }
log_step()  { echo -e "${CYAN}[STEP]${NC} $1"; log_message "STEP: $1"; }

# Log without secrets — redacts password-like values
log_safe() {
    local msg="$1"
    msg="$(echo "$msg" | sed -E 's/(password|passwd|pass|pwd)[=: ]+[^ ,]+/\1=***/Ig')"
    log_message "$msg"
}

press_any_key() {
    if [[ "$PTTOOLS_NONINTERACTIVE" == "1" ]]; then
        return 0
    fi
    echo -e "${YELLOW}按任意键继续...${NC}"
    read -n 1 -r -s || true
    echo
}

confirm_yes() {
    local prompt="${1:-确认继续?}"
    if [[ "$PTTOOLS_ASSUME_YES" == "1" || "$PTTOOLS_NONINTERACTIVE" == "1" ]]; then
        return 0
    fi
    local ans
    read -r -p "$(echo -e "${YELLOW}${prompt} [Y/n]: ${NC}")" ans
    [[ -z "$ans" || "$ans" =~ ^[Yy]$ ]]
}

confirm_danger() {
    local prompt="${1:-这是危险操作，输入 yes 确认}"
    # --yes / ASSUME_YES 不能跳过危险确认；非交互需显式 PTTOOLS_CONFIRM_DANGER=yes
    if [[ "$PTTOOLS_NONINTERACTIVE" == "1" || ! -t 0 ]]; then
        if [[ "${PTTOOLS_CONFIRM_DANGER:-}" == "yes" ]]; then
            return 0
        fi
        log_error "危险操作被阻止：请设置 PTTOOLS_CONFIRM_DANGER=yes（--yes 无效）"
        return 1
    fi
    local ans
    read -r -p "$(echo -e "${RED}${prompt}: ${NC}")" ans
    [[ "$ans" == "yes" ]]
}

check_root() {
    log_step "检查 root 权限..."
    if [[ $EUID -ne 0 ]]; then
        log_error "此脚本需要 root 权限运行（sudo 或 root）"
        exit 1
    fi
    log_info "root 权限检查通过"
}

check_system() {
    log_step "检测系统类型..."
    if [[ -f /etc/redhat-release ]]; then
        DISTRO="centos"
        if command -v dnf &>/dev/null; then
            PM="dnf"
        else
            PM="yum"
        fi
        OS_VERSION="$(cat /etc/redhat-release)"
    elif [[ -f /etc/debian_version ]]; then
        DISTRO="debian"
        PM="apt"
        if [[ -f /etc/os-release ]]; then
            OS_VERSION="$(grep PRETTY_NAME /etc/os-release | cut -d'"' -f2)"
        else
            OS_VERSION="Debian $(cat /etc/debian_version)"
        fi
    else
        log_error "不支持的系统（仅支持 Debian/Ubuntu 与 CentOS/RHEL）"
        uname -a
        exit 1
    fi
    log_info "系统: $DISTRO | $OS_VERSION | 包管理器: $PM"
    export DISTRO PM OS_VERSION
}

update_system() {
    log_step "更新软件包索引..."
    if [[ "$DISTRO" == "debian" ]]; then
        if apt-get update -y &>> "$PTTOOLS_LOG_FILE"; then
            log_info "系统更新成功"
        else
            log_warn "系统更新失败，继续安装"
        fi
    else
        if $PM makecache -y &>> "$PTTOOLS_LOG_FILE" || $PM check-update &>> "$PTTOOLS_LOG_FILE" || true; then
            log_info "系统软件源检查完成"
        else
            log_warn "系统更新检查失败，继续安装"
        fi
    fi
}

install_base_tools() {
    log_step "安装基础工具 (curl wget git unzip)..."
    if [[ "$DISTRO" == "debian" ]]; then
        apt-get install -y curl wget git unzip ca-certificates &>> "$PTTOOLS_LOG_FILE" || return 1
    else
        $PM install -y curl wget git unzip ca-certificates &>> "$PTTOOLS_LOG_FILE" || return 1
    fi
    for tool in curl wget; do
        if ! command -v "$tool" &>/dev/null; then
            log_error "关键工具 $tool 不可用"
            return 1
        fi
    done
    log_info "基础工具就绪"
    return 0
}

create_directories() {
    mkdir -p "$DOCKER_DIR" "$DOWNLOADS_DIR"/{complete,incomplete,watch} "$LOG_DIR" \
        "$PTTOOLS_ETC" "$PTTOOLS_BACKUP_ROOT"
    # Prefer sane perms over 777
    chown -R "${PUID}:${PGID}" "$DOWNLOADS_DIR" 2>/dev/null || true
    chmod -R 775 "$DOWNLOADS_DIR" 2>/dev/null || true
    touch "$PTTOOLS_INSTALLED"
    chmod 644 "$PTTOOLS_INSTALLED"
}

ensure_config_env() {
    create_directories
    if [[ ! -f "$PTTOOLS_CONFIG" ]]; then
        cat > "$PTTOOLS_CONFIG" << EOF
# PTtools runtime config — generated $(date -Iseconds)
PTTOOLS_VERSION=${PTTOOLS_VERSION}
DOCKER_DIR=${DOCKER_DIR}
DOWNLOADS_DIR=${DOWNLOADS_DIR}
LOG_DIR=${LOG_DIR}
GITHUB_RAW=${GITHUB_RAW}
PUID=${PUID}
PGID=${PGID}
TZ=${TZ}
EOF
        chmod 600 "$PTTOOLS_CONFIG"
    else
        # Preserve running script version so an older config.env never downgrades PTTOOLS_VERSION
        local _running_ver="${PTTOOLS_VERSION}"
        # shellcheck disable=SC1090
        source "$PTTOOLS_CONFIG"
        PTTOOLS_VERSION="${_running_ver}"
        export PTTOOLS_VERSION
    fi
}

save_config_env() {
    mkdir -p "$PTTOOLS_ETC"
    cat > "$PTTOOLS_CONFIG" << EOF
# PTtools runtime config — updated $(date -Iseconds)
PTTOOLS_VERSION=${PTTOOLS_VERSION}
DOCKER_DIR=${DOCKER_DIR}
DOWNLOADS_DIR=${DOWNLOADS_DIR}
LOG_DIR=${LOG_DIR}
GITHUB_RAW=${GITHUB_RAW}
PUID=${PUID}
PGID=${PGID}
TZ=${TZ}
EOF
    chmod 600 "$PTTOOLS_CONFIG"
}

generate_password() {
    local len="${1:-16}"
    if command -v openssl &>/dev/null; then
        openssl rand -base64 32 | tr -d '/+=' | head -c "$len"
    else
        tr -dc 'A-Za-z0-9' </dev/urandom | head -c "$len"
    fi
}

prompt_credentials() {
    # Sets: QB_USER QB_PASS (exported)
    local default_user="${1:-admin}"
    local gen
    gen="$(generate_password 16)"
    if [[ "$PTTOOLS_NONINTERACTIVE" == "1" ]]; then
        QB_USER="${PTTOOLS_USER:-$default_user}"
        QB_PASS="${PTTOOLS_PASS:-$gen}"
        export QB_USER QB_PASS
        return 0
    fi
    local username password
    read -r -p "请输入用户名 [默认: ${default_user}]: " username
    username="${username:-$default_user}"
    read -r -p "请输入密码 [回车=随机强密码]: " password
    if [[ -z "$password" ]]; then
        password="$gen"
        echo -e "${GREEN}已生成随机密码（请立即保存，日志不会记录明文）: ${WHITE}${password}${NC}"
    fi
    QB_USER="$username"
    QB_PASS="$password"
    export QB_USER QB_PASS
}

show_banner() {
    echo -e "${CYAN}"
    echo "=================================================="
    echo "           PTtools - PT工具一键安装脚本"
    echo "               作者: everettlabs"
    echo "                 版本: ${PTTOOLS_VERSION}"
    echo "=================================================="
    echo -e "${NC}"
}

show_install_summary() {
    local title="$1"
    local url="${2:-}"
    local conf="${3:-}"
    local user="${4:-}"
    echo -e "${CYAN}-------------- 安装摘要 --------------${NC}"
    echo -e "${GREEN}${title}${NC}"
    [[ -n "$url" ]]  && echo -e "访问地址: ${WHITE}${url}${NC}"
    [[ -n "$conf" ]] && echo -e "配置目录: ${WHITE}${conf}${NC}"
    [[ -n "$user" ]] && echo -e "用户名:   ${WHITE}${user}${NC}"
    echo -e "${YELLOW}密码仅刚才展示过一次，请自行妥善保存。${NC}"
    echo -e "${CYAN}--------------------------------------${NC}"
}

docker_compose_bin() {
    if docker compose version &>/dev/null; then
        echo "docker compose"
    elif command -v docker-compose &>/dev/null; then
        echo "docker-compose"
    else
        echo ""
    fi
}

ensure_dir_perms() {
    local dir="$1"
    mkdir -p "$dir"
    chown -R "${PUID}:${PGID}" "$dir" 2>/dev/null || true
    chmod -R 775 "$dir" 2>/dev/null || true
}

get_server_ip_hint() {
    echo "你的服务器IP"
}
