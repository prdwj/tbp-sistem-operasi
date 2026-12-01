#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

error_handler() {
    local line_no=$1
    local last_command=$2
    echo "[CRITICAL ERROR] Perintah '$last_command' gagal di baris $line_no!" >&2
    exit 1
}

trap 'error_handler $LINENO "$BASH_COMMAND"' ERR
trap 'echo "[INFO] Skrip dibatalkan oleh pengguna."; exit 130' INT TERM

if [ "${EUID}" -ne 0 ]; then
    echo "[ERROR] Skrip ini harus dijalankan dengan hak akses root (sudo)!" >&2
    exit 1
fi

DEPLOY_ARG="${1:-env=production}"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

echo "=== MEMULAI DEPLOYMENT INFRASTRUKTUR (${DEPLOY_ARG}) ==="

# 1. Manajemen Environment Variables (.env) secara zero-touch
if [ ! -f "${PROJECT_ROOT}/.env" ]; then
    echo "[INFO] File .env belum ada, membuat dari env.example..."
    cp "${PROJECT_ROOT}/env.example" "${PROJECT_ROOT}/.env"
fi
chmod 0600 "${PROJECT_ROOT}/.env"

set -a
# shellcheck disable=SC1091
source "${PROJECT_ROOT}/.env"
set +a

: "${APP_PORT:?Variabel APP_PORT wajib didefinisikan!}"
: "${DOMAIN_NAME:?Variabel DOMAIN_NAME wajib didefinisikan!}"
: "${DB_NAME:?Variabel DB_NAME wajib didefinisikan!}"
: "${DB_USER:?Variabel DB_USER wajib didefinisikan!}"
: "${DB_PASS:?Variabel DB_PASS wajib didefinisikan!}"

# 2. Provisioning User & Instalasi Paket
bash "${SCRIPT_DIR}/01_setup_users.sh"
bash "${SCRIPT_DIR}/02_install_deps.sh"

# 3. Deploy Aplikasi Backend & Virtual Environment Python
echo "[INFO] Menyebarkan kode aplikasi backend ke /var/www/webapp..."
cp "${PROJECT_ROOT}/app/app.py" /var/www/webapp/app.py
cp "${PROJECT_ROOT}/app/requirements.txt" /var/www/webapp/requirements.txt

mkdir -p /etc/webapp
cp "${PROJECT_ROOT}/.env" /etc/webapp/webapp.env
chown root:webapp /etc/webapp/webapp.env
chmod 0640 /etc/webapp/webapp.env

if [ ! -d /var/www/webapp/venv ]; then
    python3 -m venv /var/www/webapp/venv
fi
/var/www/webapp/venv/bin/pip install --quiet --upgrade pip
/var/www/webapp/venv/bin/pip install --quiet -r /var/www/webapp/requirements.txt

chown -R webapp:webapp /var/www/webapp /var/log/webapp

# 4. Konfigurasi Isolasi Database & Inisialisasi Skema
echo "[INFO] Mengonfigurasi isolasi database MariaDB (127.0.0.1)..."
if [ -d /etc/my.cnf.d ]; then
    cp "${PROJECT_ROOT}/configs/database.cnf" /etc/my.cnf.d/99-isolation.cnf
elif [ -d /etc/mysql/mariadb.conf.d ]; then
    cp "${PROJECT_ROOT}/configs/database.cnf" /etc/mysql/mariadb.conf.d/99-isolation.cnf
fi
systemctl restart mariadb

mysql -u root << SQL
CREATE DATABASE IF NOT EXISTS \`${DB_NAME}\`;
CREATE USER IF NOT EXISTS '${DB_USER}'@'127.0.0.1' IDENTIFIED BY '${DB_PASS}';
CREATE USER IF NOT EXISTS '${DB_USER}'@'localhost' IDENTIFIED BY '${DB_PASS}';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'127.0.0.1';
GRANT ALL PRIVILEGES ON \`${DB_NAME}\`.* TO '${DB_USER}'@'localhost';
FLUSH PRIVILEGES;
SQL

# 5. Terapkan Security Hardening, Firewall, & SELinux sebelum menyalakan service
bash "${SCRIPT_DIR}/03_configure_sec.sh"

# 6. Konfigurasi Nginx Reverse Proxy (bersihkan blok default server AlmaLinux)
echo "[INFO] Merender konfigurasi Nginx Reverse Proxy..."
rm -f /etc/nginx/sites-enabled/default
if grep -q "/usr/share/nginx/html" /etc/nginx/nginx.conf 2>/dev/null; then
    cp -n /etc/nginx/nginx.conf /etc/nginx/nginx.conf.bak
    cat << 'NGINX_MAIN' > /etc/nginx/nginx.conf
user nginx;
worker_processes auto;
error_log /var/log/nginx/error.log notice;
pid /run/nginx.pid;

include /usr/share/nginx/modules/*.conf;

events {
    worker_connections 1024;
}

http {
    log_format  main  '$remote_addr - $remote_user [$time_local] "$request" '
                      '$status $body_bytes_sent "$http_referer" '
                      '"$http_user_agent" "$http_x_forwarded_for"';

    access_log  /var/log/nginx/access.log  main;

    sendfile            on;
    tcp_nopush          on;
    keepalive_timeout   65;
    types_hash_max_size 4096;

    include             /etc/nginx/mime.types;
    default_type        application/octet-stream;

    include /etc/nginx/conf.d/*.conf;
}
NGINX_MAIN
fi

# shellcheck disable=SC2016
envsubst '${APP_PORT} ${DOMAIN_NAME}' < "${PROJECT_ROOT}/configs/nginx.conf.template" > /etc/nginx/conf.d/00-webapp.conf
nginx -t
systemctl enable --now nginx
systemctl reload nginx

# 7. Instalasi Custom Systemd Unit & Logrotate
echo "[INFO] Memasang unit systemd webapp.service & logrotate..."
cp "${PROJECT_ROOT}/systemd/webapp.service" /etc/systemd/system/webapp.service
chmod 0644 /etc/systemd/system/webapp.service
systemctl daemon-reload
systemctl enable webapp.service
systemctl restart webapp.service

cp "${PROJECT_ROOT}/configs/logrotate.conf" /etc/logrotate.d/stack
chmod 0644 /etc/logrotate.d/stack

# 8. Bangun Baseline File Integrity Monitoring (FIM)
echo "[INFO] Membangun baseline File Integrity Monitoring (SHA-256)..."
cp "${SCRIPT_DIR}/check_integrity.sh" /usr/local/bin/check_integrity.sh
chmod 0755 /usr/local/bin/check_integrity.sh
sha256sum /etc/passwd /etc/shadow /etc/ssh/sshd_config /etc/nginx/nginx.conf /etc/systemd/system/webapp.service /etc/webapp/webapp.env > /var/log/sys_baseline.sha256
chmod 0600 /var/log/sys_baseline.sha256

echo "0 * * * * root /usr/local/bin/check_integrity.sh" > /etc/cron.d/fim-check
chmod 0644 /etc/cron.d/fim-check

# 9. Verifikasi Kesehatan Akhir
sleep 2
bash "${PROJECT_ROOT}/tests/verify_health.sh" full

echo "=== DEPLOYMENT SELESAI 100% SUKSES ==="
