import http from 'k6/http';

export const options = {
    scenarios: {
        extreme_stress: {
            executor: 'constant-arrival-rate',
            rate: 20000,           // TARGET: 20,000 requests per second
            timeUnit: '1s',
            duration: '30s',       
            preAllocatedVUs: 1000, 
            maxVUs: 4000,          // Up to 4,000 users to maintain the rate
        },
    },
};

const BASE_URL = __ENV.API_URL || 'http://localhost:8080';

export default function () {
    const payload = JSON.stringify({
        source: "X",
        destination: "Y",
        fare: 1.0,
        service_type: "Z"
    });

    const params = {
        headers: { 'Content-Type': 'application/json' },
        tags: { name: 'SaveTrip' },
    };

    http.post(`${BASE_URL}/save-trip`, payload, params);
}