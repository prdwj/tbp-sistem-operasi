#!/usr/bin/env bash
set -euo pipefail

BASELINE="/var/log/sys_baseline.sha256"
if [ -f "$BASELINE" ]; then
    if ! sha256sum --status -c "$BASELINE"; then
        logger -p auth.alert "[SECURITY ALERT] Perubahan file konfigurasi ilegal terdeteksi!"
        exit 1
    fi
fi
