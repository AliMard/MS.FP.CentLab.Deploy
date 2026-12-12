# CentLab Server Deployment

## Prerequisites

1. Create the shared Docker network once on the server:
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
