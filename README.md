# CentLab Server Deployment

## Prerequisites

0. On a fresh Ubuntu server, run the setup script (configures anti-sanction DNS, updates Ubuntu, installs Docker & Compose, and creates `centlab-net`):
   ```sh
   sudo bash setup-server.sh
   ```
1. Or create the shared Docker network manually if Docker is already installed:
   ```sh
   docker network create centlab-net
   ```
2. Update the PostgreSQL password and JWT secret in `api/docker-compose.yml` before starting.
3. Ensure `fullchain.pem` and `private.key` are present in `caddy/cert/` (already copied).

## Start Services

Run each stack independently:

```sh
docker compose -f api/docker-compose.yml up -d
docker compose -f web-front/docker-compose.yml up -d
docker compose -f web-admin/docker-compose.yml up -d
docker compose -f caddy/docker-compose.yml up -d
```

## Endpoints

- Web Front: `https://centlab_test.pgu.ac.ir/`
- Admin Panel: `https://centlab_test.pgu.ac.ir/admin`
- API: `https://centlab_test.pgu.ac.ir/api`
