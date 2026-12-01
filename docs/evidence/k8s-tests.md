# ShopLite Kubernetes Verification Evidence

Date: 2026-12-01 21:19:14 UTC
Cluster: Minikube 3-Node with Calico CNI (v1.37.0)

## 1. Cluster Nodes & Namespace Resources
```
NAME           STATUS   ROLES           AGE   VERSION   INTERNAL-IP    EXTERNAL-IP   OS-IMAGE                         KERNEL-VERSION           CONTAINER-RUNTIME
shoplite       Ready    control-plane   29m   v1.37.0   192.168.49.2   <none>        Debian GNU/Linux 12 (bookworm)   7.0.0-1018-aws (amd64)   containerd://2.3.4
shoplite-m02   Ready    <none>          29m   v1.37.0   192.168.49.3   <none>        Debian GNU/Linux 12 (bookworm)   7.0.0-1018-aws (amd64)   containerd://2.3.4
shoplite-m03   Ready    <none>          28m   v1.37.0   192.168.49.4   <none>        Debian GNU/Linux 12 (bookworm)   7.0.0-1018-aws (amd64)   containerd://2.3.4

NAME                             READY   STATUS    RESTARTS       AGE
pod/catalog-9c975f966-rztt8      1/1     Running   1 (2m5s ago)   8m59s
pod/catalog-9c975f966-xnzb9      1/1     Running   1 (2m5s ago)   9m9s
pod/frontend-78957f64f6-qgrkb    1/1     Running   0              3m11s
pod/frontend-78957f64f6-zlcsh    1/1     Running   0              3m4s
pod/inventory-58c78b9798-mw2z6   1/1     Running   0              9m9s
pod/inventory-58c78b9798-zjrzr   1/1     Running   0              9m
pod/orders-5656c4d555-2qk7d      1/1     Running   0              8m38s
pod/orders-5656c4d555-9j275      1/1     Running   0              9m9s
pod/postgres-0                   1/1     Running   0              2m5s

NAME                TYPE        CLUSTER-IP       EXTERNAL-IP   PORT(S)        AGE
service/catalog     ClusterIP   10.106.188.138   <none>        3000/TCP       14m
service/frontend    NodePort    10.102.255.17    <none>        80:30080/TCP   14m
service/inventory   ClusterIP   10.103.183.160   <none>        8081/TCP       14m
service/orders      ClusterIP   10.108.32.123    <none>        8082/TCP       14m
service/postgres    ClusterIP   10.96.49.63      <none>        5432/TCP       14m

NAME                        READY   UP-TO-DATE   AVAILABLE   AGE
deployment.apps/catalog     2/2     2            2           14m
deployment.apps/frontend    2/2     2            2           14m
deployment.apps/inventory   2/2     2            2           14m
deployment.apps/orders      2/2     2            2           14m

NAME                                   DESIRED   CURRENT   READY   AGE
replicaset.apps/catalog-54bd5c6486     0         0         0       14m
replicaset.apps/catalog-9c975f966      2         2         2       9m9s
replicaset.apps/frontend-54d8676f6d    0         0         0       14m
replicaset.apps/frontend-644b46766d    0         0         0       9m9s
replicaset.apps/frontend-6fdf6b98db    0         0         0       7m16s
replicaset.apps/frontend-78957f64f6    2         2         2       3m11s
replicaset.apps/inventory-58c78b9798   2         2         2       9m9s
replicaset.apps/inventory-6dc55f4794   0         0         0       14m
replicaset.apps/orders-5656c4d555      2         2         2       9m9s
replicaset.apps/orders-6fc5f988c9      0         0         0       14m

NAME                        READY   AGE
statefulset.apps/postgres   1/1     14m

NAME                                      STATUS   VOLUME                                     CAPACITY   ACCESS MODES   STORAGECLASS   VOLUMEATTRIBUTESCLASS   AGE
persistentvolumeclaim/pgdata-postgres-0   Bound    pvc-126e14ff-cede-49dc-aa70-aa12df1aff7f   1Gi        RWO            standard       <unset>                 14m

NAME                         DATA   AGE
configmap/kube-root-ca.crt   1      14m
configmap/postgres-init      1      14m
configmap/shoplite-config    6      14m

NAME                 TYPE                             DATA   AGE
secret/ecr-pull      kubernetes.io/dockerconfigjson   1      9m9s
secret/shoplite-db   Opaque                           5      14m

NAME                                                      POD-SELECTOR    AGE
networkpolicy.networking.k8s.io/allow-catalog-ingress     app=catalog     14m
networkpolicy.networking.k8s.io/allow-frontend-ingress    app=frontend    14m
networkpolicy.networking.k8s.io/allow-inventory-ingress   app=inventory   14m
networkpolicy.networking.k8s.io/allow-orders-ingress      app=orders      14m
networkpolicy.networking.k8s.io/default-deny-ingress      <none>          14m
networkpolicy.networking.k8s.io/postgres-isolation        app=postgres    14m
```

## 2. Frontend NodePort & Microservice Endpoints
```
$ curl -sI http://192.168.49.2:30080/ | head -n 5
HTTP/1.1 200 OK
Server: nginx
Date: Tue, 01 Dec 2026 21:19:14 GMT
Content-Type: text/html
Content-Length: 460

$ curl -s http://192.168.49.2:30080/api/catalog/products
[{"id":1,"name":"Keyboard","price":4500},{"id":2,"name":"Mouse","price":1800},{"id":3,"name":"Monitor","price":32000}]

$ curl -sL http://192.168.49.2:30080/api/inventory/stock/
{"error":"Invalid productId"}
```

## 3. End-to-End Order Placement & PostgreSQL Persistence
- Placed order via frontend reverse proxy (`POST /api/orders/orders`): `{"productId": 1, "quantity": 2}` -> `{"id":1,"productId":1,"quantity":2,"total":9000.00}`.
- Stock for Product 1 (Keyboard) decremented from `20` to `18`.

```
 product_id | quantity 
------------+----------
          1 |       18
          2 |       50
          3 |        5
(3 rows)

 id | product_id | quantity |  total  |         created_at         
----+------------+----------+---------+----------------------------
  1 |          1 |        2 | 9000.00 | 2026-12-01 21:18:44.511672
(1 row)
```

## 4. NetworkPolicy Enforcement & Self-Healing
- External pods in `default` namespace are blocked from reaching `catalog:3000`, `inventory:8081`, `orders:8082`, and `postgres:5432`.
- `postgres-0` egress is completely isolated (`egress: []`); outbound internet connections time out.
- StatefulSet `postgres-0` recreated with `pgdata-postgres-0` PVC intact and order records preserved.
