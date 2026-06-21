# Infrastructure Documentation - All Deployments

## Multi-Cloud Infrastructure Map

```
┌─────────────────────────────────────────────────────────────────────┐
│                        PRODUCTION INFRASTRUCTURE                     │
│                                                                      │
│  ┌─────────────────┐  ┌──────────────────┐  ┌───────────────────┐  │
│  │   ON-PREMISE     │  │     AWS           │  │    AZURE          │  │
│  │                  │  │                   │  │                   │  │
│  │  Project #1      │  │  Project #2       │  │  Project #3      │  │
│  │  ┌────────────┐  │  │  ┌─────────────┐ │  │  ┌─────────────┐ │  │
│  │  │Nginx :443  │  │  │  │ALB (SSL)    │ │  │  │Coolify      │ │  │
│  │  │SSL/TLS     │  │  │  │Multi-tenant │ │  │  │Traefik SSL  │ │  │
│  │  │4 services  │  │  │  │routing      │ │  │  │FastAPI+Next │ │  │
│  │  └────────────┘  │  │  └─────────────┘ │  │  │PG+Redis     │ │  │
│  │  ┌────────────┐  │  │  ┌─────────────┐ │  │  └─────────────┘ │  │
│  │  │PostgreSQL  │  │  │  │EC2+Coolify  │ │  │                   │  │
│  │  │(External)  │  │  │  │RDS+S3       │ │  │  Project #4      │  │
│  │  └────────────┘  │  │  │IAM Roles    │ │  │  ┌─────────────┐ │  │
│  │                  │  │  └─────────────┘ │  │  │Coolify      │ │  │
│  └─────────────────┘  └──────────────────┘  │  │Odoo 18+PG16│ │  │
│                                              │  └─────────────┘ │  │
│  ┌──────────────────────────────────────┐   │                   │  │
│  │     COOLIFY (Self-hosted)             │   └───────────────────┘  │
│  │                                       │                          │
│  │  Project #5                           │                          │
│  │  ┌─────────────┐                     │                          │
│  │  │Traefik SSL  │                     │                          │
│  │  │Odoo 16      │                     │                          │
│  │  │4 services   │                     │                          │
│  │  └─────────────┘                     │                          │
│  └──────────────────────────────────────┘                          │
└─────────────────────────────────────────────────────────────────────┘
```

---

## Per-Project Infrastructure

### #1 nginx-docker-multiservice-deploy (On-Premise)

| Component | Configuration |
|-----------|--------------|
| **Server** | Client RDP machine (corporate network) |
| **Reverse Proxy** | Nginx 1.26 with manual SSL/TLS certificates |
| **SSL** | Full-chain cert, `HIGH:!aNULL:!MD5`, HTTP→HTTPS redirect |
| **Services** | Odoo :8069, Next.js :3003, FastAPI :8000, Node.js :3004 |
| **Database** | PostgreSQL (external managed :5432) |
| **Auth** | Microsoft Entra ID (Azure AD SSO) |
| **Container** | Docker Compose, `restart: always`, non-root |
| **Cron** | 5-min intervals, timezone-aware |
| **Logging** | logrotate + systemd journal + cron logs |

### #2 aws-rds-multitenant-erp (AWS)

| Component | Configuration |
|-----------|--------------|
| **Compute** | AWS EC2 (us-east-2) |
| **Load Balancer** | AWS ALB for SSL termination and domain routing |
| **Database** | AWS RDS PostgreSQL (managed, external) |
| **Storage** | AWS S3 per-client buckets (IAM Role access) |
| **Proxy** | Traefik via Coolify (behind ALB) |
| **Networking** | `network_mode: host` for direct port binding |
| **Multi-tenant** | 2 clients: Client A (:8069) + Client B (:8079) |
| **Health Check** | HTTP `/web/health` every 30s, 60s grace |
| **Memory** | 4GB per container, configurable soft/hard limits |
| **Config** | `envsubst` templated `odoo.conf` at runtime |

### #3 azure-fastapi-redis-stack (Azure)

| Component | Configuration |
|-----------|--------------|
| **Compute** | Azure VM |
| **Proxy** | Traefik via Coolify (Let's Encrypt) |
| **API** | FastAPI + Uvicorn (:8000) |
| **Frontend** | Next.js 20 (:3000), multi-stage Docker build |
| **Database** | PostgreSQL 15 Alpine (containerized) |
| **Cache** | Redis 7 Alpine (AOF persistence) |
| **Volumes** | `postgres_data`, `redis_data` (named) |
| **Networking** | Internal-only DB/Redis ports |

### #4 coolify-odoo-azure-deploy (Azure)

| Component | Configuration |
|-----------|--------------|
| **Compute** | Azure VM |
| **Proxy** | Traefik via Coolify (Let's Encrypt) |
| **Backend** | Odoo 18 (:8069) |
| **Database** | PostgreSQL 16 (containerized) |
| **Volumes** | `postgres_data`, `odoo_filestore`, `odoo_logs` |
| **SSH** | Ed25519 key authentication |
| **Sizing** | Dev 2vCPU/8GB → Prod 4-8vCPU/16-32GB |

### #5 traefik-microservices-selfhosted (Coolify)

| Component | Configuration |
|-----------|--------------|
| **Proxy** | Traefik via Coolify (Let's Encrypt) |
| **Backend** | Odoo 16 (:8079) |
| **Services** | Odoo + Next.js + FastAPI + Node.js |
| **Database** | PostgreSQL (containerized) |
| **Deploy** | Port-free config (Traefik-managed routing) |

---

## Network & Proxy Comparison

| Project | Proxy | SSL Method |
|---------|-------|-----------|
| #1 On-premise | Nginx (manual) | Full-chain certificate files |
| #2 AWS | ALB + Traefik | AWS Certificate Manager + Let's Encrypt |
| #3 Azure | Traefik | Let's Encrypt auto-renewal |
| #4 Azure | Traefik | Let's Encrypt auto-renewal |
| #5 Self-hosted | Traefik | Let's Encrypt auto-renewal |

---

## Database Infrastructure

| Project | Engine | Hosting | Backup Strategy |
|---------|--------|---------|----------------|
| #1 | PostgreSQL | External managed | Timestamped ZIP archives (versioned) |
| #2 | PostgreSQL | AWS RDS (us-east-2) | RDS automated snapshots + S3 |
| #3 | PostgreSQL 15 | Container (Alpine) | Docker volume persistence |
| #4 | PostgreSQL 16 | Container | Daily automated backups |
| #5 | PostgreSQL | Container | Docker volume persistence |

---

## Security Layers

```
Layer 1: SSL/TLS Termination
  - Nginx (#1): manual certs, strong ciphers
  - ALB (#2): AWS Certificate Manager
  - Traefik (#3-5): Let's Encrypt auto-renewal

Layer 2: Container Security
  - Non-root execution (USER odoo / USER nextjs)
  - Proper directory ownership (chown)
  - Memory limits per container

Layer 3: Network Isolation
  - Internal-only ports for DB/Redis
  - dbfilter for multi-tenant isolation
  - IAM Role-based S3 access (no hardcoded keys)

Layer 4: Authentication
  - Microsoft Entra ID SSO (#1)
  - PBKDF2-SHA512 password hashing
  - Environment-based secret management

Layer 5: Monitoring
  - Docker health checks (/web/health)
  - logrotate for log management
  - Cron job logging with stderr capture
```

---

## Disaster Recovery

| Component | Strategy | RTO |
|-----------|----------|-----|
| **Database (RDS)** | Automated snapshots + point-in-time recovery | < 30 min |
| **Database (Container)** | Volume backup + pg_dump | < 1 hour |
| **Application** | Docker image rebuild from Dockerfile | < 15 min |
| **Configuration** | Git-versioned (Dockerfile, compose, conf) | < 10 min |
| **Filestore** | S3 sync (AWS) / Volume mount (others) | Immediate |
| **SSL Certs** | Let's Encrypt auto-renewal / File backup | < 5 min |
