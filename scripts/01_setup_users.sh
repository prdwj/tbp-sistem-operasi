#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

getent group webapp >/dev/null || groupadd -r webapp
if ! id -u webapp >/dev/null 2>&1; then
    useradd -r -g webapp -s /sbin/nologin -d /var/www/webapp -m -c "Web Application Daemon" webapp
    echo "[SUCCESS] User sistem webapp berhasil dibuat."
else
    echo "[INFO] User sistem webapp sudah tersedia."
fi

mkdir -p /var/www/webapp/data /var/log/webapp
chown -R webapp:webapp /var/www/webapp /var/log/webapp
chmod 0750 /var/www/webapp /var/log/webapp
