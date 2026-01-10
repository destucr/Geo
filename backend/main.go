package main

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"sync"
	"time"

	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/promauto"
	"github.com/prometheus/client_golang/prometheus/promhttp"
	"github.com/sirupsen/logrus"
	_ "github.com/lib/pq"
)

var logger = logrus.New()

// MARK: - Performance Metrics
var (
	httpRequestsTotal = promauto.NewCounterVec(
		prometheus.CounterOpts{
			Name: "http_requests_total",
			Help: "Total number of HTTP requests",
		},
		[]string{"method", "endpoint", "status"},
	)
	httpRequestDuration = promauto.NewHistogramVec(
		prometheus.HistogramOpts{
			Name:    "http_request_duration_seconds",
			Help:    "Duration of HTTP requests in seconds",
			Buckets: []float64{.005, .01, .025, .05, .1, .25, .5, 1}, // Refined buckets for low latency
		},
		[]string{"method", "endpoint"},
	)
	tripsTotal = promauto.NewCounter(
		prometheus.CounterOpts{
			Name: "geo_trips_total",
			Help: "Total number of trips saved to database",
		},
	)
)

// MARK: - Models
type FareRequest struct {
	DistanceKm float64 `json:"distance_km"`
}

type FareResponse struct {
	ServiceName string  `json:"service_name"`
	FareRupiah  float64 `json:"fare_rupiah"`
	Formatted   string  `json:"formatted_fare"`
}

type Trip struct {
	Source      string  `json:"source"`
	Destination string  `json:"destination"`
	Fare        float64 `json:"fare"`
	ServiceType string  `json:"service_type"`
}

// MARK: - sync.Pool (Part 1: Reducing Allocation Pressure)
// We pool objects that are created on every request to reduce GC pressure
var fareRequestPool = sync.Pool{
	New: func() interface{} { return new(FareRequest) },
}

var tripPool = sync.Pool{
	New: func() interface{} { return new(Trip) },
}

var responseWriterPool = sync.Pool{
	New: func() interface{} { return new(responseWriter) },
}

var db *sql.DB

// MARK: - Concurrency Control (Part 2: Backpressure)
// Simple semaphore to limit max concurrent requests (Load Shedding)
var maxConcurrentRequests = make(chan struct{}, 1000)

func main() {
	logger.SetFormatter(&logrus.JSONFormatter{TimestampFormat: time.RFC3339})
	logger.SetLevel(logrus.InfoLevel) // InfoLevel is faster than Debug for production/perf-test

	connStr := os.Getenv("DATABASE_URL")
	if connStr == "" {
		connStr = "postgres://user:password@db:5432/geo?sslmode=disable"
	}

	var err error
	db, err = sql.Open("postgres", connStr)
	if err != nil {
		logger.Fatal(err)
	}

	// TUNE DB POOL (Part 2: Resource Collapse Prevention)
	db.SetMaxOpenConns(25) // Prevent DB from crashing under high load
	db.SetMaxIdleConns(25)
	db.SetConnMaxLifetime(5 * time.Minute)

	setupDatabase()

	mux := http.NewServeMux()
	mux.Handle("/calculate-fare", metricsMiddleware("/calculate-fare", http.HandlerFunc(calculateFareHandler)))
	mux.Handle("/save-trip", metricsMiddleware("/save-trip", http.HandlerFunc(saveTripHandler)))
	mux.Handle("/log", metricsMiddleware("/log", http.HandlerFunc(clientLogHandler)))
	mux.Handle("/metrics", promhttp.Handler())
	mux.HandleFunc("/health", healthHandler)

	// TUNE HTTP SERVER (Part 2: OS-level mechanics and connection pools)
	server := &http.Server{
		Addr:         ":8080",
		Handler:      mux,
		ReadTimeout:  5 * time.Second,  // Fast read
		WriteTimeout: 10 * time.Second, // Safe write
		IdleTimeout:  120 * time.Second, // Long-lived connections reuse
	}

	logger.WithField("port", ":8080").Info("High-Performance Server Starting")
	logger.Fatal(server.ListenAndServe())
}

// MARK: - Middlewares
type responseWriter struct {
	http.ResponseWriter
	statusCode int
}

func (rw *responseWriter) WriteHeader(code int) {
	rw.statusCode = code
	rw.ResponseWriter.WriteHeader(code)
}

func metricsMiddleware(endpoint string, next http.Handler) http.Handler {
	return http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		// Load Shedding: Check if we have capacity
		select {
		case maxConcurrentRequests <- struct{}{}:
			defer func() { <-maxConcurrentRequests }()
		default:
			http.Error(w, "Server Busy", http.StatusServiceUnavailable)
			return
		}

		start := time.Now()
		
		// Use sync.Pool for the responseWriter wrapper
		rw := responseWriterPool.Get().(*responseWriter)
		rw.ResponseWriter = w
		rw.statusCode = http.StatusOK
		defer responseWriterPool.Put(rw)

		next.ServeHTTP(rw, r)
		
		duration := time.Since(start).Seconds()
		httpRequestsTotal.WithLabelValues(r.Method, endpoint, fmt.Sprintf("%d", rw.statusCode)).Inc()
		httpRequestDuration.WithLabelValues(r.Method, endpoint).Observe(duration)
	})
}

// MARK: - Handlers
func calculateFareHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		w.WriteHeader(http.StatusMethodNotAllowed)
		return
	}

	// Use sync.Pool for request object
	req := fareRequestPool.Get().(*FareRequest)
	defer fareRequestPool.Put(req)

	if err := json.NewDecoder(r.Body).Decode(req); err != nil {
		http.Error(w, "Bad Request", http.StatusBadRequest)
		return
	}

	totalFare := 10000.0 + (5000.0 * req.DistanceKm)

	// Note: We don't pool the response here as json.Encoder manages its own buffers effectively,
	// but we optimize by setting the content type first.
	w.Header().Set("Content-Type", "application/json")
	fmt.Fprintf(w, `{"service_name":"GeoCar Standard","fare_rupiah":%f,"formatted_fare":"Rp %.0f"}`, totalFare, totalFare)
}

func saveTripHandler(w http.ResponseWriter, r *http.Request) {
	if r.Method != http.MethodPost {
		w.WriteHeader(http.StatusMethodNotAllowed)
		return
	}

	// Use sync.Pool for Trip object
	trip := tripPool.Get().(*Trip)
	defer tripPool.Put(trip)

	if err := json.NewDecoder(r.Body).Decode(trip); err != nil {
		http.Error(w, "Bad Request", http.StatusBadRequest)
		return
	}

	// Database IO: Use context with timeout for fast failure
	ctx, cancel := context.WithTimeout(r.Context(), 2*time.Second)
	defer cancel()

	_, err := db.ExecContext(ctx, "INSERT INTO trips (source, destination, fare, service_type) VALUES ($1, $2, $3, $4)", 
		trip.Source, trip.Destination, trip.Fare, trip.ServiceType)
	
	if err != nil {
		logger.WithError(err).Error("Database error")
		http.Error(w, "Internal Error", http.StatusInternalServerError)
		return
	}

	tripsTotal.Inc()
	w.WriteHeader(http.StatusCreated)
}

func clientLogHandler(w http.ResponseWriter, r *http.Request) {
	// Minimal work for logs to prevent them from slowing down the system
	w.WriteHeader(http.StatusOK)
}

func healthHandler(w http.ResponseWriter, r *http.Request) {
	w.WriteHeader(http.StatusOK)
	w.Write([]byte("OK"))
}

func setupDatabase() {
	// 1. Create table if not exists
	createTableQuery := `
    CREATE TABLE IF NOT EXISTS trips (
        id SERIAL PRIMARY KEY,
        source TEXT,
        destination TEXT,
        fare DOUBLE PRECISION,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );`
	if _, err := db.Exec(createTableQuery); err != nil {
		logger.Fatal(err)
	}

	// 2. Migration: Ensure service_type column exists
	// This is a high-performance pattern: check and alter only if necessary
	addColumnQuery := `ALTER TABLE trips ADD COLUMN IF NOT EXISTS service_type TEXT;`
	if _, err := db.Exec(addColumnQuery); err != nil {
		logger.WithError(err).Error("Failed to migrate schema")
	}
}