# Technical Runbook — Operasional & Pemulihan Sistem

## 1. Ringkasan Arsitektur & Alur Trafik
Klien mengakses server melalui HTTP port `80` (Nginx). Nginx meneruskan permintaan ke Gunicorn pada `127.0.0.1:8000`, yang selanjutnya terhubung ke MariaDB pada `127.0.0.1:3306`. Konfigurasi kredensial disimpan terpisah pada `/etc/webapp/webapp.env` dengan hak akses `0640` (`root:webapp`).

## 2. Deployment & Idempotensi
Skrip `scripts/deploy_all.sh` dirancang idempoten dengan `set -euo pipefail` serta *error trapping*:
- Menjalankan ulang `sudo ./scripts/deploy_all.sh env=production` memperbarui konfigurasi tanpa duplikasi user, database, atau aturan firewall.
- Verifikasi pasca-deployment dijalankan otomatis melalui `./tests/verify_health.sh full`.

## 3. Hardening Keamanan & Integritas Berkas
- **Firewall & Jaringan:** Hanya layanan `ssh`, `http`, dan `https` yang dibuka pada zona `public`. Port `3306` dan `8000` diblokir dari luar dan hanya mengikat `127.0.0.1`.
- **SELinux (Enforcing):** Boolean `httpd_can_network_connect` aktif; direktori `/var/www/webapp/venv/bin` berlabel `bin_t` dan `/var/log/webapp` berlabel `httpd_log_t`.
- **File Integrity Monitoring (FIM):** Baseline SHA-256 disimpan di `/var/log/sys_baseline.sha256` dan diaudit setiap jam oleh `/etc/cron.d/fim-check` menggunakan `/usr/local/bin/check_integrity.sh`.
- **Manajemen Log:** `/etc/logrotate.d/stack` merotasi log Nginx dan aplikasi setiap hari dengan retensi 30 hari dan kompresi otomatis.

## 4. Prosedur Pemulihan Insiden (Troubleshooting)
- **Aplikasi Backend Mati:** Systemd otomatis me-restart Gunicorn dalam 1 detik. Untuk pemeriksaan manual:
  ```bash
  sudo systemctl status webapp.service
  sudo journalctl -xeu webapp.service -n 50 --no-pager
