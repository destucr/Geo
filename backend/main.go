package main

import (
	"context"
	"database/sql"
	"encoding/json"
	"fmt"
	"os"
	"strconv"
	"strings"
	"time"

	"github.com/buger/jsonparser"
	_ "github.com/lib/pq"
	"github.com/prometheus/client_golang/prometheus"
	"github.com/prometheus/client_golang/prometheus/promauto"
	"github.com/prometheus/client_golang/prometheus/promhttp"
	amqp "github.com/rabbitmq/amqp091-go"
	"github.com/sirupsen/logrus"
	"github.com/valyala/fasthttp"
	"github.com/valyala/fasthttp/fasthttpadaptor"
)

var logger = logrus.New()

// MARK: - Metrics
var (
	httpRequestsTotal = promauto.NewCounterVec(prometheus.CounterOpts{
		Name: "http_requests_total",
		Help: "Total number of HTTP requests.",
	}, []string{"method", "endpoint", "status"})

	httpRequestDuration = promauto.NewHistogramVec(prometheus.HistogramOpts{
		Name:    "http_request_duration_seconds",
		Help:    "Duration of HTTP requests.",
		Buckets: prometheus.DefBuckets,
	}, []string{"method", "endpoint"})

	tripsSavedTotal = promauto.NewCounter(prometheus.CounterOpts{
		Name: "geo_trips_total",
		Help: "Total number of trips successfully saved.",
	})
)

// MARK: - Models
type Trip struct {
	Source      string  `json:"source"`
	Destination string  `json:"destination"`
	Fare        float64 `json:"fare"`
	ServiceType string  `json:"service_type"`
}

var db *sql.DB
var rabbitConn *amqp.Connection
var rabbitChan *amqp.Channel

const queueName = "trips_queue"

func main() {
	logger.SetFormatter(&logrus.JSONFormatter{TimestampFormat: time.RFC3339})
	logger.SetLevel(logrus.InfoLevel)

	// DB Setup
	connStr := os.Getenv("DATABASE_URL")
	if connStr == "" {
		dbUser := os.Getenv("DB_USER")
		dbPass := os.Getenv("DB_PASSWORD")
		dbName := os.Getenv("DB_NAME")
		dbHost := os.Getenv("DB_HOST")
		if dbHost == "" { dbHost = "db" }
		if dbUser != "" && dbPass != "" && dbName != "" {
			connStr = fmt.Sprintf("postgres://%s:%s@%s:5432/%s?sslmode=disable", dbUser, dbPass, dbHost, dbName)
		} else {
			logger.Fatal("Database configuration (DATABASE_URL or DB_USER/PASS/NAME) is required")
		}
	}

	var err error
	// Retry Database connection
	for i := 0; i < 15; i++ {
		db, err = sql.Open("postgres", connStr)
		if err == nil {
			err = db.Ping()
			if err == nil {
				break
			}
		}
		logger.Infof("Waiting for Database... (attempt %d) - %v", i+1, err)
		time.Sleep(5 * time.Second)
	}
	if err != nil {
		logger.Fatal("Could not connect to Database:", err)
	}

	db.SetMaxOpenConns(100)
	db.SetMaxIdleConns(100)
	setupDatabase()

	// RabbitMQ Setup
	rabbitURL := os.Getenv("RABBITMQ_URL")
	if rabbitURL == "" {
		rUser := os.Getenv("RABBIT_USER")
		rPass := os.Getenv("RABBIT_PASSWORD")
		rHost := os.Getenv("RABBIT_HOST")
		if rHost == "" { rHost = "rabbitmq" }
		if rUser != "" && rPass != "" {
			rabbitURL = fmt.Sprintf("amqp://%s:%s@%s:5672/", rUser, rPass, rHost)
		} else {
			logger.Fatal("RabbitMQ configuration (RABBITMQ_URL or RABBIT_USER/PASS) is required")
		}
	}

	// Retry RabbitMQ connection
	for i := 0; i < 10; i++ {
		rabbitConn, err = amqp.Dial(rabbitURL)
		if err == nil {
			break
		}
		logger.Infof("Waiting for RabbitMQ... (attempt %d)", i+1)
		time.Sleep(5 * time.Second)
	}
	if err != nil {
		logger.Fatal("Could not connect to RabbitMQ:", err)
	}
	defer rabbitConn.Close()

	rabbitChan, err = rabbitConn.Channel()
	if err != nil {
		logger.Fatal("Could not open RabbitMQ channel:", err)
	}
	defer rabbitChan.Close()

	_, err = rabbitChan.QueueDeclare(queueName, true, false, false, false, nil)
	if err != nil {
		logger.Fatal("Could not declare RabbitMQ queue:", err)
	}

	// Start Background Consumer
	go startRabbitWorker()

	prometheusHandler := fasthttpadaptor.NewFastHTTPHandler(promhttp.Handler())

	requestHandler := func(ctx *fasthttp.RequestCtx) {
		start := time.Now()
		path := string(ctx.Path())
		method := string(ctx.Method())

		defer func() {
			status := strconv.Itoa(ctx.Response.StatusCode())
			httpRequestsTotal.WithLabelValues(method, path, status).Inc()
			httpRequestDuration.WithLabelValues(method, path).Observe(time.Since(start).Seconds())
		}()

		switch path {
		case "/calculate-fare":
			handleCalculateFareFast(ctx)
		case "/save-trip":
			handleSaveTripFast(ctx)
		case "/log":
			handleLog(ctx)
		case "/health":
			ctx.SetStatusCode(fasthttp.StatusOK)
			ctx.SetBodyString("OK")
		case "/metrics":
			prometheusHandler(ctx)
		default:
			ctx.Error("Not Found", fasthttp.StatusNotFound)
		}
	}

	logger.Info("v4 RabbitMQ-backed FASTHTTP Server Starting on :8080")
	if err := fasthttp.ListenAndServe(":8080", requestHandler); err != nil {
		logger.Fatalf("Error in ListenAndServe: %s", err)
	}
}

func handleCalculateFareFast(ctx *fasthttp.RequestCtx) {
	distance, err := jsonparser.GetFloat(ctx.PostBody(), "distance_km")
	if err != nil {
		ctx.SetStatusCode(fasthttp.StatusBadRequest)
		return
	}

	rawFare := 10000.0 + (5000.0 * distance)
	totalFare := float64(int((rawFare+250)/500) * 500)

	ctx.SetContentType("application/json")
	fmt.Fprintf(ctx, `{"service_name":"GeoCar","fare_rupiah":%.0f,"formatted_fare":"Rp %.0f"}`, totalFare, totalFare)
}

func handleSaveTripFast(ctx *fasthttp.RequestCtx) {
	body := ctx.PostBody()
	
	// Quick extraction to validate
	source, _ := jsonparser.GetString(body, "source")
	dest, _ := jsonparser.GetString(body, "destination")
	fare, _ := jsonparser.GetFloat(body, "fare")
	service, _ := jsonparser.GetString(body, "service_type")

	trip := Trip{
		Source:      source,
		Destination: dest,
		Fare:        fare,
		ServiceType: service,
	}

	payload, _ := json.Marshal(trip)

	err := rabbitChan.PublishWithContext(context.Background(), "", queueName, false, false, amqp.Publishing{
		ContentType:  "application/json",
		DeliveryMode: amqp.Persistent,
		Body:         payload,
	})

	if err != nil {
		logger.WithError(err).Error("Failed to publish to RabbitMQ")
		ctx.SetStatusCode(fasthttp.StatusServiceUnavailable)
		return
	}

	tripsSavedTotal.Inc()
	ctx.SetStatusCode(fasthttp.StatusCreated)
}

func startRabbitWorker() {
	msgs, err := rabbitChan.Consume(queueName, "", false, false, false, false, nil)
	if err != nil {
		logger.Fatal("Failed to register a consumer:", err)
	}

	batchSize := 500
	ticker := time.NewTicker(500 * time.Millisecond)
	defer ticker.Stop()

	var batch []*Trip
	var deliveries []amqp.Delivery

	flush := func() {
		if len(batch) == 0 { return }
		
		err := performExtremeBatchInsert(batch)
		if err != nil {
			logger.WithError(err).Error("Batch insert failed")
			// In production, we should Nack and requeue or send to a DLQ
		} else {
			for _, d := range deliveries { d.Ack(false) }
		}

		batch = batch[:0]
		deliveries = deliveries[:0]
	}

	for {
		select {
		case d := <-msgs:
			var trip Trip
			if err := json.Unmarshal(d.Body, &trip); err == nil {
				batch = append(batch, &trip)
				deliveries = append(deliveries, d)
			}
			if len(batch) >= batchSize { flush() }
		case <-ticker.C:
			flush()
		}
	}
}

func performExtremeBatchInsert(trips []*Trip) error {
	if len(trips) == 0 { return nil }

	valueStrings := make([]string, 0, len(trips))
	valueArgs := make([]interface{}, 0, len(trips)*4)
	for i, trip := range trips {
		offset := i * 4
		valueStrings = append(valueStrings, fmt.Sprintf("($%d, $%d, $%d, $%d)", offset+1, offset+2, offset+3, offset+4))
		valueArgs = append(valueArgs, trip.Source, trip.Destination, trip.Fare, trip.ServiceType)
	}

	stmt := fmt.Sprintf("INSERT INTO trips (source, destination, fare, service_type) VALUES %s", strings.Join(valueStrings, ","))
	_, err := db.Exec(stmt, valueArgs...)
	return err
}

func handleLog(ctx *fasthttp.RequestCtx) {
	var body map[string]interface{}
	if err := json.Unmarshal(ctx.PostBody(), &body); err != nil {
		ctx.SetStatusCode(fasthttp.StatusBadRequest)
		return
	}

	message, _ := body["message"].(string)
	level, _ := body["level"].(string)

	logEntry := logger.WithFields(logrus.Fields{
		"client_ip": ctx.RemoteIP().String(),
		"user_agent": string(ctx.UserAgent()),
	})

	switch strings.ToUpper(level) {
	case "ERROR":
		logEntry.Error(message)
	case "WARN":
		logEntry.Warn(message)
	default:
		logEntry.Info(message)
	}

	ctx.SetStatusCode(fasthttp.StatusOK)
}

func setupDatabase() {
	createTableQuery := `
    CREATE TABLE IF NOT EXISTS trips (
        id SERIAL PRIMARY KEY,
        source TEXT,
        destination TEXT,
        fare DOUBLE PRECISION,
        service_type TEXT,
        created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
    );`
	if _, err := db.Exec(createTableQuery); err != nil {
		logger.Fatal(err)
	}
}