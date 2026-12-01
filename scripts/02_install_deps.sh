#!/usr/bin/env bash
set -euo pipefail
IFS=$'\n\t'

if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    source /etc/os-release
    OS_ID="$ID"
else
    echo "[ERROR] Berkas /etc/os-release tidak ditemukan!" >&2
    exit 1
fi

case "$OS_ID" in
    rhel|rocky|almalinux|fedora)
        echo "[INFO] Menginstal paket pada keluarga RHEL ($OS_ID)..."
        dnf install -y nginx mariadb-server python3 python3-pip gettext policycoreutils-python-utils cronie
        systemctl enable --now mariadb crond
        ;;
    ubuntu|debian)
        echo "[INFO] Menginstal paket pada keluarga Debian/Ubuntu ($OS_ID)..."
        export DEBIAN_FRONTEND=noninteractive
        apt-get update -y
        apt-get install -y nginx mariadb-server python3 python3-pip python3-venv gettext-base cron
        systemctl enable --now mariadb cron
        ;;
    *)
        echo "[ERROR] Distro $OS_ID belum didukung!" >&2
        exit 1
        ;;
esac
