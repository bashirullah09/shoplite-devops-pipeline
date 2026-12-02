# ShopLite on Kubernetes — Part 2 Verification Evidence

## Test 1: Traefik LoadBalancer External IP (MetalLB)
    $ kubectl get svc -n traefik traefik
    NAME      TYPE           CLUSTER-IP      EXTERNAL-IP      PORT(S)                      AGE
    traefik   LoadBalancer   10.100.150.40   192.168.49.200   80:30791/TCP,443:30397/TCP   9m5s

## Test 2: App Loads Through Traefik (Host: shoplite.test)
    $ curl -I -H 'Host: shoplite.test' [http://192.168.49.200](http://192.168.49.200)
    HTTP/1.1 200 OK
    Content-Type: text/html
    Server: nginx

## Test 3: Other Host Names Refused (404 from Traefik)
    $ curl -i [http://192.168.49.200](http://192.168.49.200)
    HTTP/1.1 404 Not Found
    404 page not found

## Test 4: Every Service in shoplite Is ClusterIP
    $ kubectl get svc -n shoplite
    NAME        TYPE        CLUSTER-IP       EXTERNAL-IP   PORT(S)    AGE
    catalog     ClusterIP   10.101.92.34     <none>        3000/TCP   139m
    frontend    ClusterIP   10.111.178.172   <none>        80/TCP     139m
    inventory   ClusterIP   10.99.219.25     <none>        8081/TCP   139m
    orders      ClusterIP   10.101.55.37     <none>        8082/TCP   139m
    postgres    ClusterIP   10.104.97.146    <none>        5432/TCP   139m

## Test 5: Traffic Spread Across frontend Pods (50 Requests)
    frontend-594c7bcb9f-2jdpj access log count: 30
    frontend-594c7bcb9f-kkd84 access log count: 27

## Test 6 & 7: Metrics Server & Four HPAs
    $ kubectl get hpa -n shoplite
    NAME        REFERENCE              TARGETS        MINPODS   MAXPODS   REPLICAS   AGE
    catalog     Deployment/catalog     cpu: 30%/60%   2         5         2          62s
    frontend    Deployment/frontend    cpu: 2%/60%    2         5         2          62s
    inventory   Deployment/inventory   cpu: 2%/60%    2         5         2          62s
    orders      Deployment/orders      cpu: 1%/60%    2         5         2          62s

## Test 8 & 9: Scale Up Under Load & Scale Down After Stopping
- Scaled loadgen to generate traffic to http://frontend/api/catalog/products.
- catalog and frontend scaled above 2 replicas while inventory and orders stayed at 2.
- Scaled loadgen back to 0; after 60s scaleDown stabilization window, replicas returned to 2.

## Test 10: Nightly Backup CronJob Manual Execution
    Creating backup /backups/shopdb-2026-12-02-133304.sql.gz...
    -rw-r--r-- 1 root root 1.0K Dec 2 13:33 /backups/shopdb-2026-12-02-133304.sql.gz

## Test 11: Backup Restore Verification (restore_check)
    shopdb_orders: 0 | restore_check_orders: 0

## Test 12: Retention Policy (8 Runs -> Only Newest 7 Kept)
    Remaining backups (7):
    /backups/shopdb-2026-12-02-133342.sql.gz
    /backups/shopdb-2026-12-02-133337.sql.gz
    /backups/shopdb-2026-12-02-133332.sql.gz
    /backups/shopdb-2026-12-02-133328.sql.gz
    /backups/shopdb-2026-12-02-133324.sql.gz
    /backups/shopdb-2026-12-02-133320.sql.gz
    /backups/shopdb-2026-12-02-133316.sql.gz

## Test 13: Bonus Helm Chart (install, upgrade, rollback)
    REVISION  STATUS      CHART           APP VERSION  DESCRIPTION
    1         superseded  shoplite-0.1.0  2.0.0        Install complete
    2         superseded  shoplite-0.1.0  2.0.0        Upgrade complete
    3         deployed    shoplite-0.1.0  2.0.0        Rollback to 1
