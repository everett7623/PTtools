#!/bin/bash
# VPS Optimization Module for PTtools
# Optimizes VPS settings for PT traffic performance

set -euo pipefail

# Colors
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

# Backup directory
BACKUP_DIR="/etc/pttools/backups/optimize_$(date +%Y%m%d_%H%M%S)"
SYSCTL_OPT_FILE="/etc/sysctl.d/99-pt-network-optimization.conf"

log_info() {
    echo -e "${GREEN}[OPTIMIZE]${NC} $*"
}

log_warn() {
    echo -e "${YELLOW}[OPTIMIZE]${NC} $*"
}

log_error() {
    echo -e "${RED}[OPTIMIZE]${NC} $*"
}

# Create system backup
backup_system_config() {
    log_info "Creating system configuration backup..."

    mkdir -p "$BACKUP_DIR"

    cp -p /etc/sysctl.conf "$BACKUP_DIR/" 2>/dev/null || true
    cp -rp /etc/sysctl.d/ "$BACKUP_DIR/" 2>/dev/null || true
    cp -p /etc/security/limits.conf "$BACKUP_DIR/" 2>/dev/null || true
    cp -rp /etc/security/limits.d/ "$BACKUP_DIR/" 2>/dev/null || true

    sysctl -a > "$BACKUP_DIR/sysctl_current.txt" 2>/dev/null || true

    log_info "Backup created at: $BACKUP_DIR"
}

# Check whether BBR is available (built-in or loadable module)
bbr_is_available() {
    if sysctl -n net.ipv4.tcp_available_congestion_control 2>/dev/null | grep -qw bbr; then
        return 0
    fi
    if command -v modprobe &>/dev/null && modprobe tcp_bbr 2>/dev/null; then
        sysctl -n net.ipv4.tcp_available_congestion_control 2>/dev/null | grep -qw bbr && return 0
    fi
    return 1
}

# Optimize TCP/IP stack (and BBR if supported)
optimize_network_stack() {
    log_info "Optimizing network stack for PT traffic..."

    mkdir -p /etc/sysctl.d
    cat > "$SYSCTL_OPT_FILE" << 'EOF'
# PT Tools Network Optimization
# Optimized for high-throughput BitTorrent traffic

# Core Network Buffer Sizes
net.core.rmem_max = 134217728
net.core.wmem_max = 134217728
net.core.rmem_default = 31457280
net.core.wmem_default = 31457280
net.core.optmem_max = 40960

# TCP Buffer Sizes (min, default, max)
net.ipv4.tcp_rmem = 8192 87380 134217728
net.ipv4.tcp_wmem = 8192 65536 134217728
net.ipv4.tcp_mem = 786432 1048576 26777216

# Connection Management
net.core.somaxconn = 65535
net.core.netdev_max_backlog = 65536
net.core.netdev_budget = 600
net.ipv4.tcp_max_syn_backlog = 65536
net.ipv4.tcp_max_tw_buckets = 2000000
net.ipv4.tcp_tw_reuse = 1
net.ipv4.tcp_fin_timeout = 15
net.ipv4.tcp_keepalive_time = 300
net.ipv4.tcp_keepalive_intvl = 30
net.ipv4.tcp_keepalive_probes = 3

# Port Range for Connections
net.ipv4.ip_local_port_range = 2000 65535

# TCP Performance
net.ipv4.tcp_fastopen = 3
net.ipv4.tcp_mtu_probing = 1
net.ipv4.tcp_timestamps = 1
net.ipv4.tcp_sack = 1
net.ipv4.tcp_window_scaling = 1

# Connection Tracking (applied only when nf_conntrack is loaded; sysctl -e ignores unknown keys)
net.netfilter.nf_conntrack_max = 2097152
net.netfilter.nf_conntrack_tcp_timeout_established = 1800

# Security
net.ipv4.tcp_syncookies = 1
net.ipv4.tcp_rfc1337 = 1
net.ipv4.conf.all.rp_filter = 1
net.ipv4.conf.default.rp_filter = 1
EOF

    # Use -e so kernels without nf_conntrack / IPv6 modules don't abort optimization
    sysctl -e -p "$SYSCTL_OPT_FILE" || log_warn "Some sysctl keys were skipped by the kernel"

    log_info "Network stack optimization completed"
}

# Setup BBR congestion control (idempotent, supports built-in and modular tcp_bbr)
setup_bbr() {
    log_info "Setting up BBR congestion control..."

    if bbr_is_available; then
        mkdir -p /etc/modules-load.d
        if modinfo tcp_bbr &>/dev/null; then
            echo "tcp_bbr" > /etc/modules-load.d/bbr.conf
        fi

        if ! grep -q '^net\.core\.default_qdisc' "$SYSCTL_OPT_FILE" 2>/dev/null; then
            {
                echo ""
                echo "# BBR Congestion Control"
                echo "net.core.default_qdisc = fq"
                echo "net.ipv4.tcp_congestion_control = bbr"
            } >> "$SYSCTL_OPT_FILE"
        fi

        sysctl -e -p "$SYSCTL_OPT_FILE" || true
        log_info "BBR congestion control enabled"
    else
        log_warn "BBR not available in current kernel ($(uname -r))"
    fi
}

# Optimize file descriptor limits
optimize_filesystem() {
    log_info "Optimizing file descriptor limits for torrent workloads..."

    mkdir -p /etc/security/limits.d
    cat > /etc/security/limits.d/99-pt-limits.conf << 'EOF'
# PT Tools File Descriptor Limits
* soft nofile 1048576
* hard nofile 1048576
* soft nproc 131072
* hard nproc 131072
root soft nofile 1048576
root hard nofile 1048576
root soft nproc 131072
root hard nproc 131072
EOF

    if command -v systemctl &>/dev/null && systemctl --version &>/dev/null; then
        mkdir -p /etc/systemd/system.conf.d/
        cat > /etc/systemd/system.conf.d/99-pt-limits.conf << 'EOF'
[Manager]
DefaultLimitNOFILE=1048576
DefaultLimitNPROC=131072
EOF

        mkdir -p /etc/systemd/user.conf.d/
        cat > /etc/systemd/user.conf.d/99-pt-limits.conf << 'EOF'
[Manager]
DefaultLimitNOFILE=1048576
DefaultLimitNPROC=131072
EOF

        systemctl daemon-reload || true
    fi

    log_info "File descriptor optimization completed"
}

# Optimize disk I/O
optimize_disk_io() {
    log_info "Optimizing disk I/O scheduler..."

    local disks
    disks="$(lsblk -dno NAME 2>/dev/null | grep -E '^(sd|vd|nvme)' || true)"
    if [[ -z "$disks" ]]; then
        log_warn "No sd/vd/nvme block devices detected; skipping disk I/O tuning"
        return 0
    fi

    local disk rotational
    for disk in $disks; do
        rotational="$(cat "/sys/block/${disk}/queue/rotational" 2>/dev/null || echo "1")"

        if [[ "$rotational" == "0" ]]; then
            if [[ -w "/sys/block/${disk}/queue/scheduler" ]]; then
                echo none > "/sys/block/${disk}/queue/scheduler" 2>/dev/null || \
                echo noop > "/sys/block/${disk}/queue/scheduler" 2>/dev/null || true
                log_info "Set none/noop scheduler for SSD: $disk"
            fi
        else
            if [[ -w "/sys/block/${disk}/queue/scheduler" ]]; then
                echo mq-deadline > "/sys/block/${disk}/queue/scheduler" 2>/dev/null || \
                echo deadline > "/sys/block/${disk}/queue/scheduler" 2>/dev/null || true
                log_info "Set deadline scheduler for HDD: $disk"
            fi
        fi

        if [[ -w "/sys/block/${disk}/queue/read_ahead_kb" ]]; then
            echo 2048 > "/sys/block/${disk}/queue/read_ahead_kb" 2>/dev/null || true
        fi
    done

    log_info "Disk I/O optimization completed"
}

# Optimize swap settings (idempotent)
optimize_swap() {
    log_info "Optimizing swap settings..."

    if ! grep -q '^vm\.swappiness' "$SYSCTL_OPT_FILE" 2>/dev/null; then
        cat >> "$SYSCTL_OPT_FILE" << 'EOF'

# Swap / Dirty Page Tuning
vm.swappiness = 10
vm.vfs_cache_pressure = 50
vm.dirty_ratio = 20
vm.dirty_background_ratio = 10
EOF
    fi

    sysctl -e -p "$SYSCTL_OPT_FILE" || true

    log_info "Swap optimization completed"
}

# Install and configure monitoring tools
setup_monitoring() {
    log_info "Setting up performance monitoring..."

    if command -v apt-get &>/dev/null; then
        apt-get update -y || true
        apt-get install -y htop iotop iftop nethogs vnstat sysstat || log_warn "Some monitoring packages failed to install"
    elif command -v dnf &>/dev/null; then
        dnf install -y htop iotop iftop nethogs vnstat sysstat || log_warn "Some monitoring packages failed to install"
    elif command -v yum &>/dev/null; then
        yum install -y htop iotop iftop nethogs vnstat sysstat || log_warn "Some monitoring packages failed to install"
    fi

    if command -v systemctl &>/dev/null; then
        systemctl enable sysstat 2>/dev/null || true
        systemctl start sysstat 2>/dev/null || true
    fi

    log_info "Performance monitoring tools step finished"
}

# Create optimization report
generate_report() {
    mkdir -p /etc/pttools
    local report_file="/etc/pttools/optimization_report_$(date +%Y%m%d_%H%M%S).txt"
    local os_name cc estab load_avg

    os_name="$(grep -m1 '^PRETTY_NAME=' /etc/os-release 2>/dev/null | cut -d'"' -f2 || uname -s)"
    cc="$(sysctl -n net.ipv4.tcp_congestion_control 2>/dev/null || echo 'unknown')"
    estab="$(ss -s 2>/dev/null | awk '/estab/{print $4}' | head -1 || true)"
    load_avg="$(uptime 2>/dev/null | awk -F'load average:' '{print $2}' || echo 'N/A')"

    cat > "$report_file" << EOF
PT Tools VPS Optimization Report
Generated: $(date)
================================

System Information:
- Kernel: $(uname -r)
- OS: ${os_name}
- CPU: $(nproc 2>/dev/null || echo '?') cores
- RAM: $(free -h 2>/dev/null | awk '/Mem:/{print $2}' || echo '?')
- Disk: $(df -h / 2>/dev/null | awk 'NR==2{print $2}' || echo '?')

Applied Optimizations:
1. Network Stack: Optimized TCP buffers and connection handling
2. BBR: ${cc}
3. File Descriptors: $(ulimit -n)
4. Disk Schedulers: Optimized for SSD/HDD
5. Swap Settings: Reduced swappiness to 10

Network Settings:
$(sysctl -a 2>/dev/null | grep -E "net\.core\.(r|w)mem_(max|default)" || true)

Current Performance:
- Load Average:${load_avg}
- Network Connections (estab): ${estab:-0}

Backup Location: ${BACKUP_DIR}
================================
EOF

    log_info "Optimization report saved to: $report_file"
    cat "$report_file"
}

# Revert optimizations
revert_optimizations() {
    log_warn "Reverting system optimizations..."

    rm -f "$SYSCTL_OPT_FILE"
    rm -f /etc/security/limits.d/99-pt-limits.conf
    rm -f /etc/systemd/system.conf.d/99-pt-limits.conf
    rm -f /etc/systemd/user.conf.d/99-pt-limits.conf
    rm -f /etc/modules-load.d/bbr.conf

    sysctl -e --system >/dev/null 2>&1 || sysctl -e -p 2>/dev/null || true
    if command -v systemctl &>/dev/null; then
        systemctl daemon-reload || true
    fi

    log_info "System optimizations reverted"
}

# Main optimization function
main() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root"
        exit 1
    fi

    log_info "Starting VPS optimization for PT traffic..."

    backup_system_config
    optimize_network_stack
    setup_bbr
    optimize_filesystem
    optimize_disk_io
    optimize_swap
    setup_monitoring
    generate_report

    log_info "VPS optimization completed successfully!"
    log_info "A system reboot is recommended to apply all changes"
}

if [[ "${1:-}" == "revert" ]]; then
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root"
        exit 1
    fi
    revert_optimizations
else
    main
fi
