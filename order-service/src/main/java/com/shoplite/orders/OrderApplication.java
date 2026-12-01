package com.shoplite.orders;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.boot.SpringApplication;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RestController;
import org.springframework.web.client.HttpClientErrorException;
import org.springframework.web.client.RestTemplate;

import java.math.BigDecimal;
import java.util.Collections;
import java.util.List;
import java.util.Map;

@SpringBootApplication
@RestController
@SuppressWarnings({"unchecked", "rawtypes"})
public class OrderApplication {

    private final JdbcTemplate jdbc;
    private final RestTemplate rest = new RestTemplate();

    @Value("${catalog.url}")
    private String catalogUrl;

    @Value("${inventory.url}")
    private String inventoryUrl;

    public OrderApplication(JdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    public static void main(String[] args) {
        SpringApplication.run(OrderApplication.class, args);
    }

    @GetMapping("/health")
    public ResponseEntity health() {
        try {
            jdbc.queryForObject("SELECT 1", Integer.class);
            return ResponseEntity.ok(Collections.singletonMap("status", "ok"));
        } catch (Exception e) {
            return ResponseEntity.status(503).body(Collections.singletonMap("status", "error"));
        }
    }

    @GetMapping("/orders")
    public List getOrders() {
        String sql = "SELECT id, product_id AS \"productId\", quantity, total, created_at AS \"createdAt\" FROM orders ORDER BY id DESC";
        return jdbc.queryForList(sql);
    }

    @PostMapping("/orders")
    public ResponseEntity createOrder(@RequestBody Map body) {
        Object pObj = body.get("productId");
        Object qObj = body.get("quantity");

        if (pObj == null || qObj == null) {
            return ResponseEntity.badRequest().body(Collections.singletonMap("error", "Invalid productId or quantity"));
        }

        int productId = Integer.parseInt(pObj.toString());
        int quantity = Integer.parseInt(qObj.toString());

        if (quantity <= 0) {
            return ResponseEntity.badRequest().body(Collections.singletonMap("error", "Invalid productId or quantity"));
        }

        BigDecimal price;
        try {
            Map productBody = rest.getForObject(catalogUrl + "/products/" + productId, Map.class);
            Object priceObj = productBody.get("price");
            price = new BigDecimal(priceObj.toString());
        } catch (HttpClientErrorException.NotFound e) {
            return ResponseEntity.badRequest().body(Collections.singletonMap("error", "Unknown product"));
        } catch (Exception e) {
            return ResponseEntity.status(502).body(Collections.singletonMap("error", "Catalog service unavailable"));
        }

        try {
            rest.postForEntity(
                inventoryUrl + "/stock/reserve",
                Map.of("productId", productId, "quantity", quantity),
                Map.class
            );
        } catch (HttpClientErrorException.Conflict e) {
            return ResponseEntity.status(HttpStatus.CONFLICT).body(Collections.singletonMap("error", "Not enough stock"));
        } catch (Exception e) {
            return ResponseEntity.status(502).body(Collections.singletonMap("error", "Inventory service unavailable"));
        }

        BigDecimal total = price.multiply(BigDecimal.valueOf(quantity));
        String insertSql = "INSERT INTO orders (product_id, quantity, total) VALUES (?, ?, ?) RETURNING id, product_id AS \"productId\", quantity, total, created_at AS \"createdAt\"";
        Map savedOrder = jdbc.queryForMap(insertSql, productId, quantity, total);
        return ResponseEntity.status(HttpStatus.CREATED).body(savedOrder);
    }
}
