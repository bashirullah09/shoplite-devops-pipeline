# ShopLite — Containerized Microservices & Automated CI/CD Pipeline

A multi-service e-commerce platform containerized with hardened, multi-stage Alpine Docker images, isolated Docker networks, PostgreSQL persistence, and automated CI/CD deployment to AWS ECR & EC2 via GitHub Actions.

## Architecture

- **Frontend (`shop-frontend`)**: React SPA served via non-root Alpine Nginx reverse proxy (`:8080`), enforcing strict `Host` header validation (`444` drop on bare IP/invalid hosts).
- **Catalog Service (`shop-catalog`)**: Node.js REST API managing product listings and pricing.
- **Inventory Service (`shop-inventory`)**: Go microservice handling atomic stock reservations.
- **Order Service (`shop-orders`)**: Spring Boot (Java 21 custom `jlink` runtime) orchestrating catalog lookups, stock reservation, and order persistence.
- **Database (`postgres`)**: PostgreSQL 17 Alpine running on an `--internal` isolated Docker network (`backend-net`) with named volume (`pgdata`) persistence.

## Quick Start

1. Copy `.env.example` to `.env` and configure strong credentials and `SERVER_NAME`.
2. Run `./scripts/up.sh` to start the isolated 5-container stack.
3. Run `./scripts/down.sh` to stop the stack while preserving PostgreSQL volume data.
