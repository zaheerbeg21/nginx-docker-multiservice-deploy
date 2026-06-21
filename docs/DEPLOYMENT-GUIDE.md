# Deployment Guide - All Projects

## Deployment Matrix

| # | Repository | Method | Platform | Trigger |
|---|-----------|--------|----------|---------|
| 1 | nginx-docker-multiservice-deploy | Manual (Docker + Nginx) | On-premise RDP | Batch scripts |
| 2 | aws-rds-multitenant-erp | Coolify CI/CD | AWS EC2 | Git push to deploy branch |
| 3 | azure-fastapi-redis-stack | Coolify CI/CD | Azure VM | Git push |
| 4 | coolify-odoo-azure-deploy | Coolify CI/CD | Azure VM | Git push |
| 5 | traefik-microservices-selfhosted | Coolify CI/CD | Self-hosted | Git push |

---

## #1 nginx-docker-multiservice-deploy (On-Premise)

### Prerequisites

- Docker & Docker Compose
- Nginx 1.26+
- Node.js 18+ | Python 3.10+
- PostgreSQL client tools
- SSL certificates (fullchain + private key)

### Deploy

```bash
# 1. Build and start Odoo container
docker-compose up -d --build

# 2. Build and start frontend
cd frontend && npm install && npm run build && npm start

# 3. Configure Nginx
sudo cp nginx.conf /etc/nginx/sites-available/app
sudo ln -s /etc/nginx/sites-available/app /etc/nginx/sites-enabled/
sudo nginx -t && sudo systemctl reload nginx

# 4. Setup cron jobs
chmod +x scripts/setup_cron.sh && ./scripts/setup_cron.sh

# 5. Verify all services
curl -k https://localhost/web            # ERP
curl -k https://localhost/mrc            # Frontend
curl -k https://localhost/map-location   # GPS API
curl -k https://localhost/offline        # Offline attendance
```

### SSL Certificate Renewal

```bash
cp fullchain.crt /etc/nginx/ssl/
cp private.key /etc/nginx/ssl/
nginx -t && systemctl reload nginx
```

---

## #2 aws-rds-multitenant-erp (AWS + Coolify)

### Prerequisites

- AWS EC2 with Coolify installed
- AWS RDS PostgreSQL endpoint
- AWS S3 buckets (per client)
- IAM Role attached to EC2 for S3 access

### Deploy (Automated via Coolify)

```bash
# Deploy Client A
git push origin deploy/client-a

# Deploy Client B
git push origin deploy/client-b

# Manual build with cache bust
docker-compose build --build-arg CACHEBUST=$(date +%s)
docker-compose up -d
```

### Entrypoint Flow

```
Container Start
    ├── Wait for PostgreSQL (pg_isready loop)
    ├── Generate odoo.conf via envsubst
    ├── Apply monkey-patches (SAVEPOINT compatibility)
    ├── Create compatibility views
    ├── Detect & repair missing tables
    ├── Clear stale asset bundles
    └── Launch Odoo
```

---

## #3 azure-fastapi-redis-stack (Azure + Coolify)

### Deploy

```bash
git push origin main     # Triggers Coolify deployment

# Manual start
docker-compose up -d --build

# Services
# API:    http://localhost:8000
# Admin:  http://localhost:3000
# DB:     localhost:5432 (internal)
# Redis:  localhost:6379 (internal)
```

---

## #4 coolify-odoo-azure-deploy (Azure + Coolify)

### Deploy

```bash
cp .env.example .env     # Configure credentials
docker-compose up -d --build
# Access at http://localhost:8069
```

---

## #5 traefik-microservices-selfhosted (Coolify)

### Deploy

```bash
git push origin main
# Coolify handles: build → deploy → SSL → routing
```

---

## Common Docker Operations

```bash
# Build
docker-compose build [--no-cache]

# Start / Stop / Restart
docker-compose up -d
docker-compose down
docker-compose restart [service]

# Logs
docker-compose logs -f [service]
docker-compose logs --tail=100 [service]

# Shell access
docker exec -it <container> bash

# Resource monitoring
docker stats
docker ps --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"
```

---

## Database Operations

### Backup

```bash
pg_dump -h <host> -U <user> -d <db> -F c -f backup_$(date +%Y%m%d_%H%M%S).dump
zip backup_$(date +%Y%m%d).zip backup_*.dump
```

### Restore

```bash
pg_restore -h <host> -U <user> -d <db> -c backup.dump
```

### Migrations

```bash
cd scripts && node timezone_migration.js
node comprehensive_splitting_fix.js --incremental
node process_overlapping_entries_cron.js --dry-run --verbose
```

---

## Health Checks

```bash
# HTTP endpoints
curl -s -o /dev/null -w "%{http_code}" https://<domain>/web

# Docker health
docker inspect --format='{{.State.Health.Status}}' <container>

# Database
psql -h <host> -U <user> -d <db> -c "SELECT 1;"
pg_isready -h <host> -p <port> -U <user>
```

---

## Troubleshooting

| Issue | Diagnosis | Fix |
|-------|-----------|-----|
| Container won't start | `docker-compose logs <service>` | Check env vars and deps |
| Nginx 502 | `curl localhost:8069` | Ensure upstream is running |
| DB connection failed | `pg_isready -h <host>` | Check host, port, creds |
| SSL errors | `openssl s_client -connect <host>:443` | Verify cert chain |
| Stale assets | Browser shows old JS/CSS | Clear `ir_attachment` assets |
| Cron not running | `crontab -l && tail logs/cron.log` | Check timezone and path |
| S3 sync failing | Check IAM Role on EC2 | No access keys needed |
| Coolify deploy fails | Check Coolify dashboard | Verify webhook + Dockerfile |
| Memory issues | `docker stats` | Adjust memory limits |
