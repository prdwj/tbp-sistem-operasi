#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

echo "[INFO] Menonaktifkan legacy network services yang rentan..."
for svc in telnet.socket rsh.socket rexec.socket tftp.socket avahi-daemon; do
    if systemctl is-active --quiet "$svc" 2>/dev/null; then
        systemctl stop "$svc"
    fi
    if systemctl is-enabled --quiet "$svc" 2>/dev/null; then
        systemctl disable "$svc"
    fi
done

echo "[INFO] Menegakkan hak akses berkas sensitif..."
chmod 0600 /etc/shadow /etc/gshadow
chmod 0644 /etc/passwd /etc/group
chmod 0440 /etc/sudoers

echo "[INFO] Mengunci akun sistem tidak aktif..."
for user in bin daemon adm lp sync shutdown halt mail operator games ftp; do
    if id "$user" &>/dev/null; then
        passwd -l "$user" >/dev/null 2>&1 || true
    fi
done

echo "[INFO] Mengonfigurasi Firewall..."
if command -v firewall-cmd >/dev/null 2>&1 && systemctl is-active --quiet firewalld; then
    firewall-cmd --permanent --zone=public --add-service=http >/dev/null
    firewall-cmd --permanent --zone=public --add-service=https >/dev/null
    firewall-cmd --permanent --zone=public --add-service=ssh >/dev/null
    firewall-cmd --permanent --zone=public --remove-port=3306/tcp >/dev/null 2>&1 || true
    firewall-cmd --permanent --zone=public --remove-port=8000/tcp >/dev/null 2>&1 || true
    firewall-cmd --reload >/dev/null
elif command -v ufw >/dev/null 2>&1; then
    ufw allow 22/tcp >/dev/null
    ufw allow 80/tcp >/dev/null
    ufw allow 443/tcp >/dev/null
    ufw --force enable >/dev/null
fi

echo "[INFO] Mengonfigurasi SELinux (jika aktif)..."
if command -v getenforce >/dev/null 2>&1 && [ "$(getenforce)" != "Disabled" ]; then
    setsebool -P httpd_can_network_connect on
    setsebool -P httpd_can_network_connect_db on
    semanage fcontext -a -t httpd_sys_content_t "/var/www/webapp(/.*)?" 2>/dev/null || \
        semanage fcontext -m -t httpd_sys_content_t "/var/www/webapp(/.*)?"
    semanage fcontext -a -t bin_t "/var/www/webapp/venv/bin(/.*)?" 2>/dev/null || \
        semanage fcontext -m -t bin_t "/var/www/webapp/venv/bin(/.*)?"
    semanage fcontext -a -t httpd_log_t "/var/log/webapp(/.*)?" 2>/dev/null || \
        semanage fcontext -m -t httpd_log_t "/var/log/webapp(/.*)?"
    restorecon -Rv /var/www/webapp /var/log/webapp /etc/webapp >/dev/null
fi
