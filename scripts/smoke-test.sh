
#!/usr/bin/env bash

set -euo pipefail

BASE_URL="${1:-http://localhost:8080}"
BASE_URL="${BASE_URL%/}"

echo "Starting TaskFlow smoke tests..."
echo "Target: $BASE_URL"

# Test frontend
echo "[1/3] Checking frontend..."
curl -fsS --max-time 10 -o /dev/null "$BASE_URL/"
echo "PASS: Frontend is accessible"

# Test backend
echo "[2/3] Checking backend..."
curl -fsS --max-time 10 "$BASE_URL/api/info" |
    jq -e '.service == "taskflow-backend"' > /dev/null

echo "PASS: Backend is responding correctly"

# Test database connectivity through the backend
echo "[3/3] Checking database connectivity..."
curl -fsS --max-time 10 "$BASE_URL/api/tasks" |
    jq -e 'type == "array"' > /dev/null

echo "PASS: Database query successful"

echo "All smoke tests passed successfully."

