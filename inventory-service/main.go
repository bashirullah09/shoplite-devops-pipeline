package main

import (
	"database/sql"
	"encoding/json"
	"fmt"
	"log"
	"net/http"
	"os"
	"strconv"
	"strings"

	_ "github.com/lib/pq"
)

var db *sql.DB

type StockResponse struct {
	ProductID int `json:"productId"`
	Quantity  int `json:"quantity"`
}

type ReserveRequest struct {
	ProductID int `json:"productId"`
	Quantity  int `json:"quantity"`
}

func writeJSON(w http.ResponseWriter, status int, data any) {
	w.Header().Set("Content-Type", "application/json")
	w.WriteHeader(status)
	json.NewEncoder(w).Encode(data)
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
	if err := db.Ping(); err != nil {
		log.Printf("Healthcheck failed: %v", err)
		writeJSON(w, http.StatusServiceUnavailable, map[string]string{"status": "error"})
		return
	}
	writeJSON(w, http.StatusOK, map[string]string{"status": "ok"})
}

func stockGetHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodGet {
		http.Error(w, "Method not allowed", http.StatusMethodNotAllowed)
		return
	}
	idStr := strings.TrimPrefix(r.URL.Path, "/stock/")
	productID, err := strconv.Atoi(idStr)
	if err != nil {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "Invalid productId"})
		return
	}

	var qty int
	err = db.QueryRow("SELECT quantity FROM stock WHERE product_id = $1", productID).Scan(&qty)
	if err == sql.ErrNoRows {
		writeJSON(w, http.StatusNotFound, map[string]string{"error": "Product stock not found"})
		return
	} else if err != nil {
		log.Printf("DB error: %v", err)
		writeJSON(w, http.StatusInternalServerError, map[string]string{"error": "Internal server error"})
		return
	}

	writeJSON(w, http.StatusOK, StockResponse{ProductID: productID, Quantity: qty})
}

func reserveHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		http.Error(w, "Method not allowed", http.StatusMethodNotAllowed)
		return
	}
	var req ReserveRequest
	if err := json.NewDecoder(r.Body).Decode(&req); err != nil || req.ProductID <= 0 || req.Quantity <= 0 {
		writeJSON(w, http.StatusBadRequest, map[string]string{"error": "Invalid payload"})
		return
	}

	var newQty int
	err := db.QueryRow(
		"UPDATE stock SET quantity = quantity - $1 WHERE product_id = $2 AND quantity >= $1 RETURNING quantity",
		req.Quantity, req.ProductID,
	).Scan(&newQty)

	if err == sql.ErrNoRows {
		writeJSON(w, http.StatusConflict, map[string]string{"error": "Insufficient stock or unknown product"})
		return
	} else if err != nil {
		log.Printf("Reserve error: %v", err)
		writeJSON(w, http.StatusInternalServerError, map[string]string{"error": "Internal server error"})
		return
	}

	log.Printf("Reserved %d units for product %d. Remaining: %d", req.Quantity, req.ProductID, newQty)
	writeJSON(w, http.StatusOK, StockResponse{ProductID: req.ProductID, Quantity: newQty})
}

func main() {
	connStr := fmt.Sprintf(
		"host=%s port=%s user=%s password=%s dbname=%s sslmode=disable",
		os.Getenv("DB_HOST"), os.Getenv("DB_PORT"), os.Getenv("DB_USER"), os.Getenv("DB_PASSWORD"), os.Getenv("DB_NAME"),
	)
	var err error
	db, err = sql.Open("postgres", connStr)
	if err != nil {
		log.Fatalf("Failed to open DB: %v", err)
	}

	http.HandleFunc("/health", healthHandler)
	http.HandleFunc("/stock/", stockGetHandler)
	http.HandleFunc("/stock/reserve", reserveHandler)

	log.Println("Inventory service listening on port 8081")
	log.Fatal(http.ListenAndServe(":8081", nil))
}
