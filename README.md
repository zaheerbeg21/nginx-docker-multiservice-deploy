# nginx-docker-multiservice-deploy
<<<<<<< HEAD

> Enterprise workforce management platform with **4 Dockerized microservices** behind **Nginx reverse proxy** with SSL/TLS termination. Deployed on-premise for a Fortune 500 manufacturing client in the Middle East.

![Docker](https://img.shields.io/badge/Docker-Containerized-2496ED?logo=docker&logoColor=white)
![Nginx](https://img.shields.io/badge/Nginx-Reverse_Proxy-009639?logo=nginx&logoColor=white)
![PostgreSQL](https://img.shields.io/badge/PostgreSQL-Database-4169E1?logo=postgresql&logoColor=white)
![Next.js](https://img.shields.io/badge/Next.js_15-Frontend-000000?logo=next.js&logoColor=white)
![Python](https://img.shields.io/badge/Python-Odoo_16-3776AB?logo=python&logoColor=white)
![FastAPI](https://img.shields.io/badge/FastAPI-Microservice-009688?logo=fastapi&logoColor=white)
![Azure AD](https://img.shields.io/badge/Azure_AD-SSO-0078D4?logo=microsoftazure&logoColor=white)
![SSL](https://img.shields.io/badge/SSL/TLS-Secured-4CAF50?logo=letsencrypt&logoColor=white)

---

## Deployment Architecture

```
Client Corporate VPN
        │
        ▼
┌──────────────────────────────────────────────┐
│   Nginx Reverse Proxy (:443 SSL/TLS)         │
│   ┌─────────────────────────────────────┐    │
│   │  TLS 1.2+ | HIGH:!aNULL:!MD5       │    │
│   │  HTTP :80 → HTTPS :443 redirect    │    │
│   └─────────────────────────────────────┘    │
│       │            │           │          │   │
│   /web, /api   /mrc        /offline   /map   │
│       │            │           │      -loc   │
│       ▼            ▼           ▼          │   │
│  ┌─────────┐ ┌─────────┐ ┌────────┐     ▼   │
│  │ Odoo 16 │ │ Next.js │ │Node.js │ ┌──────┐│
│  │ Docker  │ │  15 SSR │ │Offline │ │FastAPI││
│  │  :8069  │ │  :3003  │ │ :3004  │ │WebSocket│
│  └────┬────┘ └─────────┘ └────────┘ │ :8000 ││
│       │                              └──────┘│
└───────┼──────────────────────────────────────┘
        │
        ▼
  PostgreSQL (External Managed :5432)
```

**Deployment Type:** On-premise (Client RDP machine)
**Scale:** 200+ field technicians | 24/7 production | Multi-site operations

---

## Infrastructure Highlights

### Docker

- Custom Dockerfile on `odoo:16` base with system dependencies (LDAP, SSL, build-essential)
- Non-root container execution (`USER odoo`) for security hardening
- Docker Compose with `restart: always` and persistent volumes for filestore + logs
- Custom `entrypoint.sh` for volume permission fixes on every container start

```dockerfile
FROM odoo:16
USER root
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential gcc python3-dev libldap2-dev libsasl2-dev libssl-dev
RUN mkdir -p /var/lib/odoo/sessions /var/log/odoo \
    && chown -R odoo:odoo /var/lib/odoo /var/log/odoo
COPY ./requirements.txt /tmp/requirements.txt
RUN pip3 install --no-cache-dir -r /tmp/requirements.txt
COPY ./odoo.conf /etc/odoo/odoo.conf
COPY ./cummins-core /mnt/extra-addons/cummins-core
COPY ./custom_addons /mnt/extra-addons/custom_addons
RUN chown -R odoo:odoo /mnt/extra-addons /etc/odoo
USER odoo
```

```yaml
# docker-compose.yml
version: "3.8"
services:
  odoo:
    build: .
    restart: always
    environment:
      - ODOO_RC=/etc/odoo/odoo.conf
    volumes:
      - ./filestore:/var/lib/odoo
      - ./logs:/var/log/odoo
```

### Nginx Reverse Proxy

- SSL/TLS termination with full-chain certificates
- 4 upstream services with per-location proxy routing
- WebSocket upgrade support for real-time GPS tracking
- Static asset caching with `proxy_cache_valid`
- 512MB upload limit with 128MB buffer for database restores
- 3000s timeout tuning for long-running ERP operations
- HTTP :80 → HTTPS :443 automatic redirect

```nginx
server {
    listen 443 ssl;
    ssl_certificate     "fullchain.crt";
    ssl_certificate_key "private1.key";
    ssl_ciphers  HIGH:!aNULL:!MD5;

    location /     { proxy_pass http://127.0.0.1:8069; }   # ERP Backend
    location /mrc  { proxy_pass http://127.0.0.1:3003; }   # Next.js Frontend
    location ^~ /offline/ { proxy_pass http://127.0.0.1:3004/; }  # Offline Attendance
    location ~ ^/map-location/(\d+)$ {
        proxy_pass http://127.0.0.1:8000/map-location/$1;  # GPS WebSocket
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection 'upgrade';
    }
}
```

### Database Operations

- PostgreSQL with timestamped versioned backup strategy (ZIP archives)
- Custom SQL migration scripts for timezone normalization
- PBKDF2-HMAC-SHA512 password hashing
- Automated constraint repair and diagnostic scripts
- Python bulk data import utility

### Background Processing

- Linux crontab with 5-minute interval jobs (timezone-aware)
- Incremental time-entry overlap processor with dry-run mode
- Dedicated cron logging with stderr/stdout capture

```bash
*/5 * * * * cd /opt/app/scripts && TZ=Asia/Dubai \
  node comprehensive_splitting_fix.js --incremental >> /opt/app/logs/cron.log 2>&1
```

### Service Management

- **Linux:** systemd unit files (`After=network.target`, `KillMode=mixed`)
- **Linux:** SysV init scripts with start/stop/restart/status
- **Linux:** logrotate (copytruncate, missingok)
- **Windows:** Batch orchestration for multi-service startup

### Security

- Microsoft Entra ID (Azure AD) SSO / OAuth2 integration
- HTTPS-only with strong cipher enforcement (`HIGH:!aNULL:!MD5`)
- Non-root Docker execution
- Environment-based credential management (`.env.development` / `.env.production`)
- Proxy header injection for audit trails (`X-Real-IP`, `X-Forwarded-For`)

---

## Services

| Service | Technology | Port | Purpose |
|---------|-----------|------|---------|
| ERP Backend | Odoo 16 / Docker | 8069 | Service orders, KPIs, HR, maintenance |
| Dashboard | Next.js 15, React 19 | 3003 | Real-time KPI dashboards (SSR) |
| GPS Tracking | FastAPI + WebSocket | 8000 | Live technician location map |
| Offline Attendance | Node.js | 3004 | Field attendance with offline-first sync |

## Tech Stack

```
Reverse Proxy:   Nginx 1.26 (SSL/TLS, WebSocket, static cache)
Backend:         Odoo 16 (Docker), FastAPI, Node.js
Frontend:        Next.js 15, React 19, Tailwind CSS, Chakra UI
Database:        PostgreSQL (external managed)
Auth:            Microsoft Entra ID / Azure AD SSO
Containers:      Docker + Docker Compose
Cloud:           AWS S3, Azure AD, Nextcloud
Scripting:       Bash, PowerShell, Python, SQL
OS:              Linux (Debian) + Windows Server
```

## Quick Start

```bash
docker-compose up -d --build
cd frontend && npm install && npm run build && npm start
sudo cp nginx.conf /etc/nginx/sites-available/app
sudo nginx -t && sudo systemctl reload nginx
./scripts/setup_cron.sh
```
=======
