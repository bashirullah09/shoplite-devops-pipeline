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

---

## ShopLite on Kubernetes — Part 2 (Load Balancing, Autoscaling, Backups & Helm)

### 1. Cluster Add-ons Setup (MetalLB, Traefik & Metrics Server)
    minikube addons enable metrics-server -p shoplite

    helm repo add metallb https://metallb.github.io/metallb
    helm install metallb metallb/metallb --namespace metallb-system --create-namespace
    kubectl apply -f k8s/metallb/metallb-config.yaml

    helm repo add traefik https://traefik.github.io/charts
    helm install traefik traefik/traefik \
      --namespace traefik \
      --create-namespace \
      --version 42.3.0 \
      --set service.type=LoadBalancer \
      --set providers.kubernetesIngress.enabled=true

### 2. Deploy ShopLite Manifests
    kubectl apply -f k8s/00-namespace.yaml
    kubectl create secret generic shoplite-db -n shoplite \
      --from-literal=POSTGRES_USER=shoplite \
      --from-literal=POSTGRES_PASSWORD='<STRONG_PASSWORD>' \
      --from-literal=POSTGRES_DB=shopdb \
      --from-literal=DB_USER=shoplite \
      --from-literal=DB_PASSWORD='<STRONG_PASSWORD>'

    kubectl apply -f k8s/

Add `192.168.49.200 shoplite.test` (or SSH tunnel `-L 8080:192.168.49.200:80`) to access `http://shoplite.test`.

### 3. Why PostgreSQL Does Not Have an HPA
Stateless microservices (frontend, catalog, inventory, orders) scale horizontally by adding Pods because all state lives in PostgreSQL. Adding Pods to a single-primary PostgreSQL StatefulSet does not scale writes or safely share a single ReadWriteOnce data directory—multiple independent Postgres writers on shared storage would corrupt data, while uncoordinated instances would cause split-brain state. Database scaling requires primary/replica streaming replication, connection pooling, or sharding rather than a simple Pod HPA.

### 4. Running the Load Test
    kubectl scale deployment loadgen -n shoplite --replicas=2
    kubectl get hpa -n shoplite -w

    kubectl scale deployment loadgen -n shoplite --replicas=0

### 5. Manual Database Backup & Restore
    kubectl create job --from=cronjob/db-backup db-backup-now -n shoplite
    kubectl wait --for=condition=Complete job/db-backup-now -n shoplite --timeout=90s

    kubectl run backup-verifier --rm -i --restart=Never --image=postgres:17.4-alpine3.21 -n shoplite \
      --labels="app=db-backup" \
      --overrides='{"spec":{"containers":[{"name":"backup-verifier","image":"postgres:17.4-alpine3.21","env":[{"name":"PGPASSWORD","valueFrom":{"secretKeyRef":{"name":"shoplite-db","key":"POSTGRES_PASSWORD"}}}],"command":["/bin/sh","-c","LATEST=$(ls -1t /backups/shopdb-*.sql.gz | head -n 1); psql -h postgres -U shoplite -d postgres -c \"DROP DATABASE IF EXISTS restore_check;\" && psql -h postgres -U shoplite -d postgres -c \"CREATE DATABASE restore_check;\" && gunzip -c \"$LATEST\" | psql -h postgres -U shoplite -d restore_check >/dev/null && psql -h postgres -U shoplite -d restore_check -c \"SELECT count(*) FROM orders;\""],"volumeMounts":[{"name":"backup-vol","mountPath":"/backups"}]}],"volumes":[{"name":"backup-vol","persistentVolumeClaim":{"claimName":"db-backups"}}]}}'

### 6. Bonus Helm Chart (charts/shoplite/)
    helm lint charts/shoplite -f charts/shoplite/values-local.yaml
    helm install shoplite charts/shoplite -n shoplite -f charts/shoplite/values-local.yaml
    helm upgrade shoplite charts/shoplite -n shoplite -f charts/shoplite/values-local.yaml --set hpa.maxReplicas=6
    helm rollback shoplite 1 -n shoplite
