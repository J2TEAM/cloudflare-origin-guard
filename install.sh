#!/bin/bash
#
# Installation script for Cloudflare IP Whitelist
# Sets up the firewall script and cron job for automatic updates
#
# Usage: sudo ./install.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_PATH="/usr/local/bin/cf-firewall.sh"
CRON_SCHEDULE="0 3 * * 0"  # Every Sunday at 3:00 AM

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m'

log() { echo -e "$1"; }
log_success() { log "${GREEN}[OK]${NC} $1"; }
log_error() { log "${RED}[ERROR]${NC} $1"; }
log_warning() { log "${YELLOW}[WARNING]${NC} $1"; }

detect_ssh_port() {
    local port=""

    # Method 1: Check current SSH connection (most reliable for remote sessions)
    if [[ -n "${SSH_CONNECTION:-}" ]]; then
        port=$(echo "$SSH_CONNECTION" | awk '{print $4}')
        if [[ -n "$port" ]]; then
            echo "$port"
            return
        fi
    fi

    # Method 2: Parse sshd_config for explicit Port setting
    local config_port
    config_port=$(grep -E '^\s*Port\s+' /etc/ssh/sshd_config 2>/dev/null | awk '{print $2}' | head -1)
    if [[ -n "$config_port" ]]; then
        echo "$config_port"
        return
    fi

    # Method 3: Check listening ports via ss (no sudo needed for -tln)
    for check_port in 22 2222; do
        if ss -tln 2>/dev/null | grep -qE ":${check_port}\s"; then
            echo "$check_port"
            return
        fi
    done

    # Fallback to default
    echo "22"
}

check_root() {
    if [[ $EUID -ne 0 ]]; then
        log_error "This script must be run as root"
        log "Usage: sudo $0"
        exit 1
    fi
}

detect_package_manager() {
    if command -v apt &> /dev/null; then
        echo "apt"
    elif command -v yum &> /dev/null; then
        echo "yum"
    elif command -v dnf &> /dev/null; then
        echo "dnf"
    else
        echo "unknown"
    fi
}

install_dependencies() {
    local pkg_manager
    pkg_manager=$(detect_package_manager)

    local missing=()
    for cmd in curl jq; do
        if ! command -v "$cmd" &> /dev/null; then
            missing+=("$cmd")
        fi
    done

    if ! command -v ufw &> /dev/null; then
        missing+=("ufw")
    fi

    if [[ ${#missing[@]} -eq 0 ]]; then
        log_success "All dependencies are installed"
        return
    fi

    log "Installing missing dependencies: ${missing[*]}"

    case "$pkg_manager" in
        apt)
            apt update -qq
            apt install -y "${missing[@]}"
            ;;
        yum)
            yum install -y "${missing[@]}"
            ;;
        dnf)
            dnf install -y "${missing[@]}"
            ;;
        *)
            log_error "Unknown package manager. Please install manually: ${missing[*]}"
            exit 1
            ;;
    esac

    log_success "Dependencies installed"
}

setup_ufw() {
    # Allow override via environment, otherwise auto-detect
    local ssh_port="${SSH_PORT:-$(detect_ssh_port)}"

    # CRITICAL: Allow SSH before enabling UFW to prevent lockout
    log "Detected SSH port: $ssh_port"
    log "Allowing SSH on port $ssh_port..."
    ufw allow "$ssh_port/tcp" comment "SSH access" > /dev/null 2>&1

    if ! ufw status &> /dev/null; then
        log "Enabling UFW..."
        ufw --force enable
    fi

    local status
    status=$(ufw status | head -1)

    if [[ "$status" == *"inactive"* ]]; then
        log_warning "UFW is inactive. Enabling..."
        ufw --force enable
    fi

    log_success "UFW is active"
    log_success "SSH access preserved on port $ssh_port"
}

install_script() {
    if [[ ! -f "$SCRIPT_DIR/cf-firewall.sh" ]]; then
        log_error "cf-firewall.sh not found in $SCRIPT_DIR"
        exit 1
    fi

    cp "$SCRIPT_DIR/cf-firewall.sh" "$INSTALL_PATH"
    chmod +x "$INSTALL_PATH"

    log_success "Script installed to $INSTALL_PATH"
}

setup_cron() {
    local cron_cmd="$CRON_SCHEDULE $INSTALL_PATH >> /var/log/cf-firewall.log 2>&1"
    local cron_marker="cf-firewall"

    # Remove existing cf-firewall cron entries
    crontab -l 2>/dev/null | grep -v "$cron_marker" | crontab - 2>/dev/null || true

    # Add new cron entry
    (crontab -l 2>/dev/null || true; echo "$cron_cmd # $cron_marker") | crontab -

    log_success "Cron job configured: Every Sunday at 3:00 AM"
    log "  Schedule: $CRON_SCHEDULE"
}

run_initial_setup() {
    log ""
    log "Running initial firewall configuration..."
    log "=========================================="

    if "$INSTALL_PATH"; then
        log_success "Initial setup completed"
    else
        log_error "Initial setup failed"
        exit 1
    fi
}

show_status() {
    log ""
    log "=========================================="
    log "  Installation Complete"
    log "=========================================="
    log ""
    log "Script location: $INSTALL_PATH"
    log "Log file: /var/log/cf-firewall.log"
    log "Backup directory: /var/backup/ufw/"
    log ""
    log "Cron schedule: Every Sunday at 3:00 AM"
    log ""
    log "Commands:"
    log "  Manual update:  sudo cf-firewall.sh"
    log "  Dry run:        sudo cf-firewall.sh --dry-run"
    log "  View logs:      tail -f /var/log/cf-firewall.log"
    log "  View cron:      crontab -l"
    log "  UFW status:     sudo ufw status numbered"
    log ""
}

main() {
    log ""
    log "=========================================="
    log "  Cloudflare Firewall Installer"
    log "=========================================="
    log ""

    check_root
    install_dependencies
    setup_ufw
    install_script
    setup_cron
    run_initial_setup
    show_status
}

main "$@"
