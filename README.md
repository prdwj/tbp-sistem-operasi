# Enterprise Multi-Tier Secure Infrastructure & Automation (UK4 & UK5)

Otomasi penyediaan infrastruktur web 3-tier yang terisolasi, idempoten, dan diperkeras keamanannya pada AlmaLinux 10 / RHEL.

## Arsitektur Sistem
- **Tier 1 (Reverse Proxy):** Nginx (`0.0.0.0:80`) dengan `server_tokens off` meneruskan trafik ke backend lokal.
- **Tier 2 (Application):** Python Flask + Gunicorn (`127.0.0.1:8000`) berjalan di bawah user non-root `webapp` dengan *systemd sandboxing* (`ProtectSystem=strict`, `PrivateTmp=true`, `NoNewPrivileges=true`).
- **Tier 3 (Database):** MariaDB (`127.0.0.1:3306`) terkunci pada antarmuka *loopback* tanpa akses jaringan publik.

## Struktur Direktori
- `app/` — Kode sumber aplikasi Flask (`app.py`) dan daftar dependensi (`requirements.txt`).
- `configs/` — Template Nginx (`nginx.conf.template`), isolasi MariaDB (`database.cnf`), dan kebijakan `logrotate.conf`.
- `scripts/` — Orkestrator idempoten `deploy_all.sh`, modul user/paket/hardening (`01_`–`03_`), serta `check_integrity.sh`.
- `systemd/` — Definisi unit `webapp.service` dengan pemulihan otomatis (`RestartSec=1s`).
- `tests/` — Skrip verifikasi kesehatan layanan dan isolasi port (`health_check.sh`, `verify_health.sh`).

## Cara Deployment (Zero-Touch)
```bash
git clone [https://github.com/prdwj/tbp-sistem-operasi.git](https://github.com/prdwj/tbp-sistem-operasi.git) /tmp/tbp-deploy
cd /tmp/tbp-deploy
sudo ./scripts/deploy_all.sh env=production
