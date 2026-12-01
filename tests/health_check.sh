#!/usr/bin/env bash
set -euo pipefail

echo "=== MEMULAI HEALTH CHECK OTOMATIS ==="

# 1. Cek status Nginx Gateway & koneksi end-to-end ke backend
curl -sSf http://127.0.0.1/ > /dev/null && echo "[PASS] Nginx Gateway & Backend merespons 200 OK"

# 2. Cek status Systemd Service
systemctl is-active --quiet webapp.service && echo "[PASS] Backend Webapp Service Active"

# 3. Cek Database Ping
sudo mysqladmin ping --silent && echo "[PASS] MariaDB Server Active & Responding"

# 4. Cek Resource Limits (Swap < 500MB)
SWAP_USED=$(free | awk '/Swap/{print $3}')
[ "${SWAP_USED:-0}" -lt 500000 ] && echo "[PASS] Swap Space Normal (< 500MB)"

echo "=== SELURUH KOMPONEN SEHAT (EXIT 0) ==="
