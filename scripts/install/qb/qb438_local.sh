#!/bin/bash

# qBittorrent 4.3.8 安装脚本
# 修改自: https://raw.githubusercontent.com/iniwex5/tools/refs/heads/main/NC_QB438.sh
# 适配PTtools项目

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m'

# 可由 PTtools 传入: user pass web_port bt_port 或环境变量
QB_INSTALL_USER="${1:-${PTTOOLS_QB_USER:-admin}}"
QB_INSTALL_PASS="${2:-${PTTOOLS_QB_PASS:-}}"
QB_WEBUI_PORT="${3:-${PTTOOLS_QB_WEB_PORT:-8080}}"
QB_BT_PORT="${4:-${PTTOOLS_QB_BT_PORT:-8999}}"
if [[ -z "$QB_INSTALL_PASS" ]]; then
    if command -v openssl &>/dev/null; then
        QB_INSTALL_PASS="$(openssl rand -base64 24 | tr -d '/+=' | head -c 16)"
    else
        QB_INSTALL_PASS="$(tr -dc 'A-Za-z0-9' </dev/urandom | head -c 16)"
    fi
fi
# 首次写入配置仍用已知 PBKDF2(adminadmin)，启动后经 API 改为 QB_INSTALL_PASS
QB_BOOTSTRAP_PASS="adminadmin"

# 日志函数
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# 检查root权限
check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "此脚本需要root权限运行"
        exit 1
    fi
}

# 检查系统类型
check_system() {
    if [ -f /etc/debian_version ]; then
        OS="debian"
        log_info "检测到Debian/Ubuntu系统"
    elif [ -f /etc/redhat-release ]; then
        OS="centos" 
        log_info "检测到CentOS/RHEL系统"
    else
        log_error "不支持的系统类型"
        exit 1
    fi
}

# 安装依赖包
install_dependencies() {
    log_info "安装依赖包..."
    
    if [ "$OS" = "debian" ]; then
        apt-get update
        apt-get install -y \
            build-essential \
            cmake \
            git \
            pkg-config \
            automake \
            libtool \
            libboost-dev \
            libboost-chrono-dev \
            libboost-random-dev \
            libboost-system-dev \
            libssl-dev \
            qtbase5-dev \
            qttools5-dev-tools \
            zlib1g-dev \
            libqt5svg5-dev \
            python3
    elif [ "$OS" = "centos" ]; then
        yum groupinstall -y "Development Tools"
        yum install -y \
            cmake \
            git \
            pkgconfig \
            automake \
            libtool \
            boost-devel \
            openssl-devel \
            qt5-qtbase-devel \
            qt5-qttools-devel \
            zlib-devel \
            qt5-qtsvg-devel \
            python3
    fi
}

# 编译安装libtorrent-rasterbar
install_libtorrent() {
    log_info "编译安装libtorrent-rasterbar 1.2.19..."
    
    cd /tmp
    
    # 下载libtorrent源码
    if [ ! -f "libtorrent-rasterbar-1.2.19.tar.gz" ]; then
        wget https://github.com/arvidn/libtorrent/releases/download/v1.2.19/libtorrent-rasterbar-1.2.19.tar.gz
    fi
    
    tar xf libtorrent-rasterbar-1.2.19.tar.gz
    cd libtorrent-rasterbar-1.2.19
    
    # 配置编译选项
    ./configure \
        --enable-encryption \
        --disable-debug \
        --enable-optimizations \
        --with-libgeoip=system
    
    # 编译并安装
    make -j$(nproc)
    make install
    
    # 更新库链接
    if [ "$OS" = "debian" ]; then
        ldconfig
    elif [ "$OS" = "centos" ]; then
        echo "/usr/local/lib" > /etc/ld.so.conf.d/libtorrent.conf
        ldconfig
    fi
    
    log_info "libtorrent-rasterbar安装完成"
}

# 编译安装qBittorrent
install_qbittorrent() {
    log_info "编译安装qBittorrent 4.3.8..."
    
    cd /tmp
    
    # 下载qBittorrent源码
    if [ ! -f "qbittorrent-4.3.8.tar.gz" ]; then
        wget https://github.com/qbittorrent/qBittorrent/archive/release-4.3.8.tar.gz -O qbittorrent-4.3.8.tar.gz
    fi
    
    tar xf qbittorrent-4.3.8.tar.gz
    cd qBittorrent-release-4.3.8
    
    # 自动检测 Boost 库路径（兼容 Debian x86_64/arm64 与 CentOS/RHEL /usr/lib64）
    local boost_libdir=""
    local cand
    for cand in "/usr/lib/$(uname -m)-linux-gnu" "/usr/lib/x86_64-linux-gnu" "/usr/lib/aarch64-linux-gnu" "/usr/lib64" "/usr/lib"; do
        if [[ -d "$cand" ]] && ls "$cand"/libboost_system* &>/dev/null; then
            boost_libdir="$cand"
            break
        fi
    done

    local -a cfg_args=(--disable-gui --enable-systemd)
    [[ -n "$boost_libdir" ]] && cfg_args+=(--with-boost-libdir="$boost_libdir")

    # 配置编译选项
    ./configure "${cfg_args[@]}"
    
    # 编译并安装
    make -j$(nproc)
    make install
    
    log_info "qBittorrent编译安装完成"
}

# 创建qbittorrent用户
create_user() {
    log_info "创建qbittorrent用户..."
    
    # 删除可能存在的旧用户和目录
    userdel -r qbittorrent 2>/dev/null || true
    rm -rf /home/qbittorrent 2>/dev/null || true
    rm -rf /var/lib/qbittorrent 2>/dev/null || true
    
    # 创建系统用户，明确指定home目录为/home/qbittorrent
    useradd --system --shell /usr/sbin/nologin --home-dir /home/qbittorrent --create-home qbittorrent
    
    # 创建必要目录
    mkdir -p /home/qbittorrent/.config/qBittorrent
    mkdir -p /home/qbittorrent/.local/share/data/qBittorrent
    
    # 创建统一下载目录
    mkdir -p /opt/downloads/{complete,incomplete,watch}
    
    # 设置目录权限
    chown -R qbittorrent:qbittorrent /home/qbittorrent
    chown -R qbittorrent:qbittorrent /opt/downloads
    
    # 确保qbittorrent用户对/opt/downloads有完全控制权
    chmod -R 755 /opt/downloads
    
    log_info "用户创建完成"
}

# 配置qBittorrent
configure_qbittorrent() {
    log_info "配置qBittorrent..."
    
    # 确保配置目录存在
    mkdir -p /home/qbittorrent/.config/qBittorrent
    
    # 删除可能存在的旧配置
    rm -f /home/qbittorrent/.config/qBittorrent/qBittorrent.conf
    
    # 创建配置（启动口令为 bootstrap，随后 API 改为用户密码）
    cat > /home/qbittorrent/.config/qBittorrent/qBittorrent.conf << EOF
[BitTorrent]
Session\\DefaultSavePath=/opt/downloads
Session\\TempPath=/opt/downloads/incomplete
Session\\TempPathEnabled=true
Session\\Port=${QB_BT_PORT}

[Preferences]
Downloads\\SavePath=/opt/downloads
Downloads\\TempPath=/opt/downloads/incomplete
Downloads\\TempPathEnabled=true
Downloads\\UseIncompleteExtension=true
WebUI\\Username=${QB_INSTALL_USER}
WebUI\\Password_PBKDF2="@ByteArray(ARQ77eY1NUZaQsuDHbIMCA==:0WMRkYTUWVT9wVvdDtHAjU9b3b7uB8NR1Gur2hmQCvCDpm39Q+PsJRJPaCU51dEiz+dTzh8qbPsL8WkFljQYFQ==)"
WebUI\\LocalHostAuth=false
WebUI\\Port=${QB_WEBUI_PORT}
Connection\\PortRangeMin=${QB_BT_PORT}
Connection\\PortRangeMax=${QB_BT_PORT}

[Application]
FileLogger\\Enabled=false

[Core]
AutoDeleteAddedTorrentFile=Never

[Meta]
MigrationVersion=4
EOF

    chown qbittorrent:qbittorrent /home/qbittorrent/.config/qBittorrent/qBittorrent.conf
    chmod 600 /home/qbittorrent/.config/qBittorrent/qBittorrent.conf
    
    log_info "配置文件创建完成（用户: ${QB_INSTALL_USER}, WebUI: ${QB_WEBUI_PORT}）"
}

# 创建systemd服务
create_service() {
    log_info "创建systemd服务..."
    
    cat > /etc/systemd/system/qbittorrent.service << EOF
[Unit]
Description=qBittorrent Command Line Client
After=network.target

[Service]
Type=exec
User=qbittorrent
Group=qbittorrent
UMask=007
WorkingDirectory=/home/qbittorrent
ExecStart=/usr/local/bin/qbittorrent-nox --webui-port=${QB_WEBUI_PORT} --profile=/home/qbittorrent
Restart=on-failure
TimeoutStopSec=1800

# 环境变量
Environment=HOME=/home/qbittorrent
Environment=XDG_CONFIG_HOME=/home/qbittorrent/.config
Environment=XDG_DATA_HOME=/home/qbittorrent/.local/share

[Install]
WantedBy=multi-user.target
EOF

    # 重新加载systemd并启用服务
    systemctl daemon-reload
    systemctl enable qbittorrent
    
    log_info "systemd服务创建完成"
}

# 通过WebUI API强制设置下载路径
force_set_download_path() {
    log_info "通过WebUI API强制设置下载路径..."
    
    # 等待WebUI完全启动
    local max_attempts=15
    local attempt=1
    
    while [ $attempt -le $max_attempts ]; do
        if curl -s -f "http://localhost:${QB_WEBUI_PORT}" > /dev/null 2>&1; then
            log_info "WebUI已启动，正在配置路径与密码..."
            break
        fi
        log_info "等待WebUI启动... ($attempt/$max_attempts)"
        sleep 3
        ((attempt++))
    done
    
    if [ $attempt -gt $max_attempts ]; then
        log_warn "WebUI启动超时，跳过API配置"
        return 1
    fi
    
    local cookie_file
    cookie_file="$(mktemp)"
    chmod 600 "$cookie_file"

    local login_response
    login_response=$(curl -s -c "$cookie_file" \
        --data-urlencode "username=${QB_INSTALL_USER}" \
        --data-urlencode "password=${QB_BOOTSTRAP_PASS}" \
        "http://localhost:${QB_WEBUI_PORT}/api/v2/auth/login" 2>/dev/null)

    if [[ "$login_response" == "Ok." ]]; then
        log_info "成功登录WebUI，正在设置下载路径与密码..."

        local payload
        if command -v python3 &>/dev/null; then
            payload="$(QB_PASS_ENV="$QB_INSTALL_PASS" python3 -c 'import json,os; print(json.dumps({"save_path":"/opt/downloads","temp_path_enabled":True,"temp_path":"/opt/downloads/incomplete","web_ui_password":os.environ["QB_PASS_ENV"]}))')"
        else
            local esc_pass
            esc_pass="$(printf '%s' "$QB_INSTALL_PASS" | sed 's/\\/\\\\/g; s/"/\\"/g')"
            payload="{\"save_path\":\"/opt/downloads\",\"temp_path_enabled\":true,\"temp_path\":\"/opt/downloads/incomplete\",\"web_ui_password\":\"${esc_pass}\"}"
        fi

        curl -s -b "$cookie_file" \
            --data-urlencode "json=${payload}" \
            "http://localhost:${QB_WEBUI_PORT}/api/v2/app/setPreferences" 2>/dev/null

        rm -f "$cookie_file"

        log_info "API配置完成"
        return 0
    else
        rm -f "$cookie_file"
        log_warn "API登录失败（请手动用初始口令登录后修改密码）"
        return 1
    fi
}

# 启动qBittorrent服务并确保配置正确
start_service() {
    log_info "启动qBittorrent服务..."
    
    # 确保配置文件存在
    configure_qbittorrent
    
    # 启动服务
    systemctl start qbittorrent
    
    # 检查服务状态
    sleep 3
    if ! systemctl is-active --quiet qbittorrent; then
        log_error "qBittorrent服务启动失败"
        systemctl status qbittorrent --no-pager
        journalctl -u qbittorrent --no-pager -n 20
        exit 1
    fi
    
    log_info "qBittorrent服务启动成功"
    
    # 通过API强制设置路径
    if force_set_download_path; then
        log_info "已通过API设置下载路径"
    else
        log_warn "API设置失败，需要手动配置"
    fi
}

# 防火墙配置
configure_firewall() {
    log_info "配置防火墙..."
    
    # 检查并配置iptables/firewalld
    if command -v ufw &> /dev/null; then
        ufw allow ${QB_WEBUI_PORT}/tcp
        ufw allow ${QB_BT_PORT}/tcp
        ufw allow ${QB_BT_PORT}/udp
    elif command -v firewall-cmd &> /dev/null; then
        firewall-cmd --permanent --add-port=${QB_WEBUI_PORT}/tcp
        firewall-cmd --permanent --add-port=${QB_BT_PORT}/tcp
        firewall-cmd --permanent --add-port=${QB_BT_PORT}/udp
        firewall-cmd --reload
    fi
    
    log_info "防火墙配置完成"
}

# 显示安装完成信息
show_installation_result() {
    clear
    
    # 获取服务器IP
    SERVER_IP=$(curl -s ip.sb 2>/dev/null || curl -s ipinfo.io/ip 2>/dev/null || echo "localhost")
    
    # 获取qBittorrent端口
    QB_PORT=$(grep "Session\\\\Port=" "/home/qbittorrent/.config/qBittorrent/qBittorrent.conf" | cut -d'=' -f2 2>/dev/null || echo "8999")
    
    echo -e "${GREEN}╔══════════════════════════════════════════════════════════════╗${NC}"
    echo -e "${GREEN}║              qBittorrent 4.3.8 安装完成                    ║${NC}"
    echo -e "${GREEN}╚══════════════════════════════════════════════════════════════╝${NC}"
    echo
    echo -e "${CYAN}📋 安装信息:${NC}"
    echo -e "   qBittorrent版本: ${WHITE}4.3.8${NC}"
    echo -e "   libtorrent版本:  ${WHITE}1.2.19${NC}"
    echo -e "   安装目录:        ${WHITE}/home/qbittorrent${NC}"
    echo -e "   运行用户:        ${WHITE}qbittorrent${NC}"
    echo
    echo -e "${CYAN}访问信息:${NC}"
    echo -e "   WebUI地址:       ${WHITE}http://$SERVER_IP:${QB_WEBUI_PORT}${NC}"
    echo -e "   用户名:          ${WHITE}${QB_INSTALL_USER}${NC}"
    echo -e "   密码:            ${WHITE}${QB_INSTALL_PASS}${NC}"
    echo -e "   BT端口:          ${WHITE}${QB_BT_PORT}${NC}"
    echo
    echo -e "${YELLOW}请立即保存密码；脚本日志不会记录明文密码。${NC}"
    echo -e "${CYAN}服务管理: systemctl {start|stop|restart|status} qbittorrent${NC}"
    echo
}

# 主函数
main() {
    log_info "开始安装qBittorrent 4.3.8..."
    
    check_root
    check_system
    install_dependencies
    install_libtorrent
    install_qbittorrent
    create_user
    # 注意：这里先不调用configure_qbittorrent，在start_service中处理
    create_service
    start_service  # 这个函数会处理配置和启动
    configure_firewall
    
    # 最终验证下载路径
    log_info "验证默认下载路径设置..."
    sleep 2
    if [ -f "/home/qbittorrent/.config/qBittorrent/qBittorrent.conf" ]; then
        if grep -q "Downloads.*SavePath=/opt/downloads" "/home/qbittorrent/.config/qBittorrent/qBittorrent.conf"; then
            log_info "✓ 默认下载路径已正确设置为: /opt/downloads"
        else
            log_warn "⚠ 下载路径配置需要在WebUI中手动确认"
            log_info "请在WebUI设置中将下载路径修改为: /opt/downloads"
        fi
    fi
    
    show_installation_result
    
    log_info "安装完成！"
    log_info "================================================================"
    log_info "下载路径设置验证："
    log_info "1. 打开 WebUI: http://${SERVER_IP:-your-ip}:${QB_WEBUI_PORT}"
    log_info "2. 使用上方展示的用户名（${QB_INSTALL_USER}）与密码登录"
    log_info "3. 进入: 工具 → 选项 → 下载，确认默认保存路径为 /opt/downloads"
    log_info "================================================================"
}

# 执行主函数
main "$@"
