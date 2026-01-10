import http from 'k6/http';
import { check, sleep } from 'k6';

// Test Configuration
export const options = {
    stages: [
        { duration: '30s', target: 50 },  // Ramp up to 50 users
        { duration: '1m', target: 100 },  // Stay at 100 users (Stress phase)
        { duration: '30s', target: 0 },   // Ramp down
    ],
    thresholds: {
        http_req_duration: ['p(95)<500'], // 95% of requests must complete below 500ms
        http_req_failed: ['rate<0.01'],   // Error rate should be less than 1%
    },
};

const BASE_URL = __ENV.API_URL || 'http://localhost:8080';

export default function () {
    // 1. Simulate Fare Calculation (GET/POST logic)
    const farePayload = JSON.stringify({
        distance_km: Math.random() * 20,
    });

    const fareParams = {
        headers: { 'Content-Type': 'application/json' },
    };

    let fareRes = http.post(`${BASE_URL}/calculate-fare`, farePayload, fareParams);
    
    check(fareRes, {
        'fare status is 200': (r) => r.status === 200,
        'has fare rupiah': (r) => JSON.parse(r.body).fare_rupiah !== undefined,
    });

    sleep(1); // Think time

    // 2. Simulate Saving a Trip (Database Write)
    const tripPayload = JSON.stringify({
        source: "Performance Test Point",
        destination: "Central Station",
        fare: 15000.0,
        service_type: "GeoCar"
    });

    let saveRes = http.post(`${BASE_URL}/save-trip`, tripPayload, {
        headers: { 'Content-Type': 'application/json' },
    });

    check(saveRes, {
        'save status is 201': (r) => r.status === 201,
    });

    sleep(2); // Wait between "users"
}
