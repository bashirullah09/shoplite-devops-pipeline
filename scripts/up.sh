#!/usr/bin/env bash
set -euo pipefail

cd "$(dirname "$0")/.."

if [ ! -f .env ]; then
  echo "ERROR: .env file not found! Copy .env.example to .env first."
  exit 1
fi

set -a
source .env
set +a

IMAGE_PREFIX="${IMAGE_REGISTRY:+${IMAGE_REGISTRY}/}"
IMAGE_TAG="${IMAGE_TAG:-1.0.0}"

echo "==> Using images: ${IMAGE_PREFIX}shop-*:${IMAGE_TAG}"

echo "==> Creating Docker networks..."
docker network inspect backend-net >/dev/null 2>&1 || docker network create --internal backend-net
docker network inspect frontend-net >/dev/null 2>&1 || docker network create frontend-net

echo "==> Creating named volume for PostgreSQL..."
docker volume inspect pgdata >/dev/null 2>&1 || docker volume create pgdata

echo "==> Starting PostgreSQL (postgres)..."
if ! docker ps -q -f name='^/postgres$' | grep -q .; then
  docker rm -f postgres >/dev/null 2>&1 || true
  docker run -d \
    --name postgres \
    --network backend-net \
    --restart unless-stopped \
    -e POSTGRES_USER="${POSTGRES_USER}" \
    -e POSTGRES_PASSWORD="${POSTGRES_PASSWORD}" \
    -e POSTGRES_DB="${POSTGRES_DB}" \
    -v pgdata:/var/lib/postgresql/data \
    -v "$(pwd)/db/init.sql:/docker-entrypoint-initdb.d/init.sql:ro" \
    --health-cmd="pg_isready -U ${POSTGRES_USER} -d ${POSTGRES_DB}" \
    --health-interval=5s \
    --health-timeout=3s \
    --health-retries=10 \
    postgres:17.4-alpine3.21
fi

echo "==> Waiting for PostgreSQL to become healthy..."
until [ "$(docker inspect -f '{{.State.Health.Status}}' postgres)" = "healthy" ]; do
  sleep 2
done

echo "==> Starting Catalog Service (catalog)..."
docker rm -f catalog >/dev/null 2>&1 || true
docker run -d \
  --name catalog \
  --network backend-net \
  --restart unless-stopped \
  -e DB_HOST="${DB_HOST}" \
  -e DB_PORT="${DB_PORT}" \
  -e DB_NAME="${DB_NAME}" \
  -e DB_USER="${DB_USER}" \
  -e DB_PASSWORD="${DB_PASSWORD}" \
  "${IMAGE_PREFIX}shop-catalog:${IMAGE_TAG}"
docker network connect frontend-net catalog

echo "==> Starting Inventory Service (inventory)..."
docker rm -f inventory >/dev/null 2>&1 || true
docker run -d \
  --name inventory \
  --network backend-net \
  --restart unless-stopped \
  -e DB_HOST="${DB_HOST}" \
  -e DB_PORT="${DB_PORT}" \
  -e DB_NAME="${DB_NAME}" \
  -e DB_USER="${DB_USER}" \
  -e DB_PASSWORD="${DB_PASSWORD}" \
  "${IMAGE_PREFIX}shop-inventory:${IMAGE_TAG}"
docker network connect frontend-net inventory

echo "==> Starting Order Service (orders)..."
docker rm -f orders >/dev/null 2>&1 || true
docker run -d \
  --name orders \
  --network backend-net \
  --restart unless-stopped \
  -e SERVER_PORT=8082 \
  -e SPRING_DATASOURCE_URL="jdbc:postgresql://${DB_HOST}:${DB_PORT}/${DB_NAME}" \
  -e SPRING_DATASOURCE_USERNAME="${DB_USER}" \
  -e SPRING_DATASOURCE_PASSWORD="${DB_PASSWORD}" \
  -e CATALOG_URL="${CATALOG_URL}" \
  -e INVENTORY_URL="${INVENTORY_URL}" \
  "${IMAGE_PREFIX}shop-orders:${IMAGE_TAG}"
docker network connect frontend-net orders

echo "==> Waiting for backend services to become healthy..."
for svc in catalog inventory orders; do
  until [ "$(docker inspect -f '{{.State.Health.Status}}' "$svc")" = "healthy" ]; do
    sleep 2
  done
  echo "    - $svc is healthy"
done

echo "==> Starting Frontend (frontend)..."
docker rm -f frontend >/dev/null 2>&1 || true
docker run -d \
  --name frontend \
  --network frontend-net \
  --restart unless-stopped \
  -p 80:8080 \
  -e SERVER_NAME="${SERVER_NAME}" \
  "${IMAGE_PREFIX}shop-frontend:${IMAGE_TAG}"

until [ "$(docker inspect -f '{{.State.Health.Status}}' frontend)" = "healthy" ]; do
  sleep 2
done

echo "==> All 5 ShopLite containers are UP and HEALTHY!"
docker ps
