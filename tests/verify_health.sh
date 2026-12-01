#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
MODE="${1:-basic}"

# Jalankan pengecekan kesehatan layanan inti
bash "${SCRIPT_DIR}/health_check.sh"

if [ "$MODE" = "full" ]; then
    echo "=== MEMULAI VERIFIKASI KEAMANAN & ISOLASI JARINGAN ==="

    # Pastikan port database 3306 hanya terikat di 127.0.0.1, bukan 0.0.0.0
    if ss -tulpn | grep -qE '0\.0\.0\.0:3306|\[::\]:3306'; then
        echo "[FAIL] CRITICAL: Port 3306 terdeteksi terbuka ke publik!" >&2
        exit 1
    else
        echo "[PASS] Port Database 3306 terisolasi di loopback"
    fi

    # Pastikan port backend 8000 hanya terikat di 127.0.0.1
    if ss -tulpn | grep -qE '0\.0\.0\.0:8000|\[::\]:8000'; then
        echo "[FAIL] CRITICAL: Port Backend 8000 terdeteksi terbuka ke publik!" >&2
        exit 1
    else
        echo "[PASS] Port Backend 8000 terisolasi di loopback"
    fi

    echo "=== VERIFIKASI FULL LULUS 100% ==="
fi
