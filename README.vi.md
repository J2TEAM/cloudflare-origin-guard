# Cloudflare IP Whitelist cho UFW

Tự động whitelist dải IP của Cloudflare trên firewall UFW của server. Đảm bảo chỉ có traffic từ Cloudflare mới có thể truy cập origin server qua ports 80 và 443.

[English](README.md)

## Tại sao cần?

Khi sử dụng Cloudflare làm reverse proxy, origin server của bạn chỉ nên chấp nhận kết nối từ dải IP của Cloudflare. Điều này:

- Ngăn chặn tấn công trực tiếp bypass qua Cloudflare
- Đảm bảo mọi traffic đều đi qua các tính năng bảo mật của Cloudflare
- Giảm thiểu nguy cơ bị tấn công DDoS

## Tính năng

- Lấy dải IP từ [API chính thức của Cloudflare](https://api.cloudflare.com/client/v4/ips)
- Hỗ trợ cả IPv4 và IPv6 CIDR
- Tự động cập nhật hàng tuần qua cron
- Backup và restore rules UFW
- Chế độ dry-run để test
- Ghi log để theo dõi

## Yêu cầu

- Ubuntu/Debian (hoặc bất kỳ Linux nào có UFW)
- Quyền root
- `curl`, `jq` (tự động cài)

## Cài đặt nhanh

```bash
git clone https://github.com/J2TEAM/cloudflare-origin-guard.git
cd cloudflare-origin-guard
sudo ./install.sh
```

## Hướng dẫn cài đặt

### Cách 1: One-liner

```bash
curl -sSL https://raw.githubusercontent.com/J2TEAM/cloudflare-origin-guard/main/install.sh | sudo bash
```

### Cách 2: Thủ công

```bash
# Clone repository
git clone https://github.com/J2TEAM/cloudflare-origin-guard.git
cd cloudflare-origin-guard

# Chạy installer
sudo ./install.sh
```

Script cài đặt sẽ:
1. Cài dependencies (`curl`, `jq`, `ufw`)
2. **Tự động phát hiện và cho phép SSH** để tránh bị khóa
3. Bật UFW nếu chưa active
4. Fetch dải IP từ Cloudflare
5. Tạo rules firewall cho ports 80 và 443
6. Cài cron job chạy hàng tuần (Chủ Nhật 3:00 AM)

### SSH Port tùy chỉnh

Script tự động phát hiện port SSH. Nếu bạn dùng port khác và auto-detect không hoạt động, ghi đè bằng:

```bash
SSH_PORT=2222 sudo ./install.sh
```

## Sử dụng

### Cập nhật thủ công

```bash
sudo cf-firewall.sh
```

### Chạy thử (không thay đổi)

```bash
sudo cf-firewall.sh --dry-run
```

### Xem rules hiện tại

```bash
sudo ufw status numbered
```

### Xem log

```bash
tail -f /var/log/cf-firewall.log
```

### Xem lịch cron

```bash
crontab -l
```

## Vị trí files

| File | Đường dẫn |
|------|-----------|
| Script | `/usr/local/bin/cf-firewall.sh` |
| Log | `/var/log/cf-firewall.log` |
| Backups | `/var/backup/ufw/` |

## Lịch cập nhật

Script tự động chạy **mỗi Chủ Nhật lúc 3:00 AM**.

Dựa trên [lịch sử thay đổi IP của Cloudflare](https://www.cloudflare.com/ips/), các cập nhật rất hiếm (1-2 lần/năm), nên kiểm tra hàng tuần là quá đủ.

| Ngày | Thay đổi |
|------|----------|
| 28/09/2023 | 2405:b500::/32 thêm vào IPv6 |
| 09/05/2022 | 2405:b500::/32 xóa khỏi IPv6 |
| 08/04/2021 | Thay đổi dải IPv4 |
| 01/10/2020 | Không thay đổi |
| 07/06/2017 | 199.27.128.0/21 xóa khỏi IPv4 |

## Gỡ cài đặt

```bash
# Xóa cron job
sudo crontab -l | grep -v cf-firewall | sudo crontab -

# Xóa script
sudo rm /usr/local/bin/cf-firewall.sh

# Xóa rules Cloudflare (xóa rules có comment 'cloudflare')
sudo ufw status numbered
# Sau đó xóa từng rule theo số thứ tự
```

## API Reference

Cloudflare IP ranges API: `https://api.cloudflare.com/client/v4/ips`

Response mẫu:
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

## Đóng góp

Pull requests luôn được chào đón! Vui lòng test với `--dry-run` trước khi submit.
