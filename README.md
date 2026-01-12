# Cloudflare IP Whitelist for UFW

Automatically whitelist Cloudflare IP ranges on your server's UFW firewall. This ensures only traffic from Cloudflare can reach your origin server on ports 80 and 443.

[Tiếng Việt](README.vi.md)

## Why?

When using Cloudflare as a reverse proxy, your origin server should only accept connections from Cloudflare's IP ranges. This:

- Prevents direct attacks bypassing Cloudflare's protection
- Ensures all traffic goes through Cloudflare's security features
- Reduces exposure to DDoS attacks

## Features

- Fetches IP ranges from [Cloudflare's official API](https://api.cloudflare.com/client/v4/ips)
- Supports both IPv4 and IPv6 CIDR ranges
- Automatic weekly updates via cron
- Backup and restore UFW rules
- Dry-run mode for testing
- Logging for audit trail

## Requirements

- Ubuntu/Debian (or any Linux with UFW)
- Root access
- `curl`, `jq` (auto-installed)

## Quick Start

```bash
git clone https://github.com/J2TEAM/cloudflare-origin-guard.git
cd cloudflare-origin-guard
sudo ./install.sh
```

## Installation

### Option 1: One-liner

```bash
curl -sSL https://raw.githubusercontent.com/J2TEAM/cloudflare-origin-guard/main/install.sh | sudo bash
```

### Option 2: Manual

```bash
# Clone repository
git clone https://github.com/J2TEAM/cloudflare-origin-guard.git
cd cloudflare-origin-guard

# Run installer
sudo ./install.sh
```

The installer will:
1. Install dependencies (`curl`, `jq`, `ufw`)
2. **Auto-detect and allow SSH** to prevent lockout
3. Enable UFW if not active
4. Fetch Cloudflare IP ranges
5. Create firewall rules for ports 80 and 443
6. Set up weekly cron job (Sunday 3:00 AM)

### Custom SSH Port

The script auto-detects your SSH port. If you use a non-standard port and auto-detection fails, override it:

```bash
SSH_PORT=2222 sudo ./install.sh
```

## Usage

### Manual Update

```bash
sudo cf-firewall.sh
```

### Dry Run (no changes)

```bash
sudo cf-firewall.sh --dry-run
```

### View Current Rules

```bash
sudo ufw status numbered
```

### View Logs

```bash
tail -f /var/log/cf-firewall.log
```

### View Cron Schedule

```bash
crontab -l
```

## File Locations

| File | Location |
|------|----------|
| Script | `/usr/local/bin/cf-firewall.sh` |
| Log | `/var/log/cf-firewall.log` |
| Backups | `/var/backup/ufw/` |

## Update Schedule

The script runs automatically every **Sunday at 3:00 AM**.

Based on [Cloudflare's IP change history](https://www.cloudflare.com/ips/), updates are infrequent (1-2 times per year), so weekly checks are more than sufficient.

| Date | Change |
|------|--------|
| Sep 28, 2023 | 2405:b500::/32 added to IPv6 |
| May 9, 2022 | 2405:b500::/32 removed from IPv6 |
| Apr 8, 2021 | IPv4 range changes |
| Oct 1, 2020 | No changes |
| Jun 7, 2017 | 199.27.128.0/21 removed |

## Uninstall

```bash
# Remove cron job
sudo crontab -l | grep -v cf-firewall | sudo crontab -

# Remove script
sudo rm /usr/local/bin/cf-firewall.sh

# Remove Cloudflare rules (delete rules with 'cloudflare' comment)
sudo ufw status numbered
# Then delete each cloudflare rule by number
```

## API Reference

Cloudflare IP ranges API: `https://api.cloudflare.com/client/v4/ips`

Sample response:
```json
{
  "result": {
    "ipv4_cidrs": ["173.245.48.0/20", "103.21.244.0/22", "..."],
    "ipv6_cidrs": ["2400:cb00::/32", "2606:4700::/32", "..."],
    "etag": "38f79d050aa027e3be3865e495dcc9bc"
  },
  "success": true
}
```

## License

MIT

## Contributing

Pull requests welcome! Please test with `--dry-run` before submitting.
