#!/usr/bin/env bash
set -euo pipefail

echo "==> Stopping and removing ShopLite containers..."
docker rm -f frontend orders inventory catalog postgres 2>/dev/null || true

echo "==> Removing Docker networks..."
docker network rm frontend-net backend-net 2>/dev/null || true

if [ "${1:-}" = "--volumes" ]; then
  echo "==> Removing named volume pgdata..."
  docker volume rm pgdata 2>/dev/null || true
fi

echo "==> Done."
