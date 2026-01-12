#!/bin/bash
#
# Cloudflare IP Whitelist Script for UFW
# Automatically fetches Cloudflare IP ranges and configures UFW firewall
#
# Usage: sudo ./cf-firewall.sh [--dry-run]

set -euo pipefail

# Configuration
CF_API_URL="https://api.cloudflare.com/client/v4/ips"
LOG_FILE="/var/log/cf-firewall.log"
BACKUP_DIR="/var/backup/ufw"
PORTS=(80 443)
CF_COMMENT="cloudflare"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

DRY_RUN=false
if [[ "${1:-}" == "--dry-run" ]]; then
    DRY_RUN=true
fi

log() {
    local message="[$(date '+%Y-%m-%d %H:%M:%S')] $1"
    echo -e "$message"
    if [[ "$DRY_RUN" == false ]]; then
        echo "$message" >> "$LOG_FILE"
    fi
}

log_success() {
    log "${GREEN}[SUCCESS]${NC} $1"
}

log_error() {
    log "${RED}[ERROR]${NC} $1"
}

log_warning() {
    log "${YELLOW}[WARNING]${NC} $1"
}

check_root() {
    if [[ $EUID -ne 0 && "$DRY_RUN" == false ]]; then
        log_error "Script must be run as root. Use: sudo $0"
        exit 1
    fi
}

check_dependencies() {
    local missing=()

    for cmd in curl jq ufw; do
        if ! command -v "$cmd" &> /dev/null; then
            missing+=("$cmd")
        fi
    done

    if [[ ${#missing[@]} -gt 0 ]]; then
        log_error "Missing dependencies: ${missing[*]}"
        log "Install with: sudo apt install ${missing[*]}"
        exit 1
    fi
}

fetch_cloudflare_ips() {
    log "Fetching Cloudflare IP ranges from API..."

    local response
    response=$(curl -s --fail --max-time 30 "$CF_API_URL")

    if [[ -z "$response" ]]; then
        log_error "Failed to fetch Cloudflare IPs - empty response"
        exit 1
    fi

    local success
    success=$(echo "$response" | jq -r '.success')

    if [[ "$success" != "true" ]]; then
        log_error "API returned error: $(echo "$response" | jq -r '.errors')"
        exit 1
    fi

    echo "$response"
}

backup_ufw_rules() {
    if [[ "$DRY_RUN" == true ]]; then
        log "[DRY-RUN] Would backup UFW rules"
        return
    fi

    mkdir -p "$BACKUP_DIR"
    local backup_file="$BACKUP_DIR/ufw-backup-$(date '+%Y%m%d-%H%M%S').rules"

    ufw status numbered > "$backup_file" 2>/dev/null || true
    log "Backed up UFW rules to: $backup_file"

    # Keep only last 10 backups
    ls -t "$BACKUP_DIR"/ufw-backup-*.rules 2>/dev/null | tail -n +11 | xargs -r rm -f
}

remove_old_cf_rules() {
    log "Removing old Cloudflare rules..."

    if [[ "$DRY_RUN" == true ]]; then
        log "[DRY-RUN] Would remove rules with comment '$CF_COMMENT'"
        return
    fi

    # Get all rule numbers with cloudflare comment (in reverse order to delete safely)
    local rules
    rules=$(ufw status numbered 2>/dev/null | grep -i "$CF_COMMENT" | grep -oP '^\[\s*\K[0-9]+' | sort -rn || true)

    if [[ -z "$rules" ]]; then
        log "No existing Cloudflare rules found"
        return
    fi

    for rule_num in $rules; do
        yes | ufw delete "$rule_num" > /dev/null 2>&1 || true
    done

    local count
    count=$(echo "$rules" | wc -w)
    log "Removed $count old Cloudflare rules"
}

add_cf_rules() {
    local response="$1"

    # Extract IP ranges
    local ipv4_cidrs
    local ipv6_cidrs
    ipv4_cidrs=$(echo "$response" | jq -r '.result.ipv4_cidrs[]')
    ipv6_cidrs=$(echo "$response" | jq -r '.result.ipv6_cidrs[]')

    local ipv4_count
    local ipv6_count
    ipv4_count=$(echo "$ipv4_cidrs" | wc -l)
    ipv6_count=$(echo "$ipv6_cidrs" | wc -l)

    log "Found $ipv4_count IPv4 and $ipv6_count IPv6 ranges"

    if [[ "$DRY_RUN" == true ]]; then
        log "[DRY-RUN] Would add the following rules:"
        for port in "${PORTS[@]}"; do
            log "  - Allow from $ipv4_count IPv4 CIDRs to port $port"
            log "  - Allow from $ipv6_count IPv6 CIDRs to port $port"
        done
        return
    fi

    local added=0

    # Add IPv4 rules
    for cidr in $ipv4_cidrs; do
        for port in "${PORTS[@]}"; do
            if ufw allow from "$cidr" to any port "$port" proto tcp comment "$CF_COMMENT" > /dev/null 2>&1; then
                ((added++))
            fi
        done
    done

    # Add IPv6 rules
    for cidr in $ipv6_cidrs; do
        for port in "${PORTS[@]}"; do
            if ufw allow from "$cidr" to any port "$port" proto tcp comment "$CF_COMMENT" > /dev/null 2>&1; then
                ((added++))
            fi
        done
    done

    log_success "Added $added firewall rules for Cloudflare IPs"
}

show_summary() {
    local response="$1"

    local etag
    etag=$(echo "$response" | jq -r '.result.etag')

    echo ""
    echo "=========================================="
    echo "  Cloudflare Firewall Update Summary"
    echo "=========================================="
    echo "  ETag: $etag"
    echo "  Ports: ${PORTS[*]}"
    echo "  Log: $LOG_FILE"
    echo "=========================================="
    echo ""

    if [[ "$DRY_RUN" == false ]]; then
        log "Current UFW status:"
        ufw status | head -20
    fi
}

main() {
    log "========== Cloudflare Firewall Update Started =========="

    if [[ "$DRY_RUN" == true ]]; then
        log_warning "Running in DRY-RUN mode - no changes will be made"
    fi

    check_root
    check_dependencies

    local response
    response=$(fetch_cloudflare_ips)

    backup_ufw_rules
    remove_old_cf_rules
    add_cf_rules "$response"

    show_summary "$response"

    log_success "Cloudflare firewall update completed"
}

main "$@"
