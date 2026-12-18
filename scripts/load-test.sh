
#!/usr/bin/env bash

set -euo pipefail

BASE_URL="${1:-http://localhost:8080}"
BASE_URL="${BASE_URL%/}"
MODE="${2:-normal}"
DURATION="${3:-30}"

# Validate duration
if ! [[ "$DURATION" =~ ^[1-9][0-9]*$ ]]; then
    echo "ERROR: Duration must be a positive integer."
    exit 1
fi

# Select endpoint based on test mode
case "$MODE" in
    normal)
        ENDPOINT="/api/tasks"
        ;;
    errors)
        ENDPOINT="/api/chaos?error_rate=0.8"
        ;;
    slow)
        ENDPOINT="/api/chaos?delay_ms=1200"
        ;;
    *)
        echo "ERROR: Mode must be normal, errors or slow."
        exit 1
        ;;
esac

TOTAL=0
SUCCESS=0
FAILED=0
SERVER_ERRORS=0
CONNECTION_ERRORS=0

END_TIME=$((SECONDS + DURATION))

echo "Starting TaskFlow load test..."
echo "Target: $BASE_URL$ENDPOINT"
echo "Mode: $MODE"
echo "Duration: ${DURATION}s"

while (( SECONDS < END_TIME )); do

    TOTAL=$((TOTAL + 1))

    if STATUS_CODE=$(curl -sS \
        --connect-timeout 3 \
        --max-time 10 \
        -o /dev/null \
        -w '%{http_code}' \
        "$BASE_URL$ENDPOINT"); then

        case "$STATUS_CODE" in
            2??)
                SUCCESS=$((SUCCESS + 1))
                ;;
            5??)
                FAILED=$((FAILED + 1))
                SERVER_ERRORS=$((SERVER_ERRORS + 1))
                ;;
            *)
                FAILED=$((FAILED + 1))
                ;;
        esac

    else
        FAILED=$((FAILED + 1))
        CONNECTION_ERRORS=$((CONNECTION_ERRORS + 1))
    fi

    sleep 0.1

done

ERROR_RATE=$(awk -v f="$FAILED" -v t="$TOTAL" \
    'BEGIN {printf "%.2f", (t > 0 ? f/t*100 : 0)}')

echo ""
echo "========== LOAD TEST RESULTS =========="
echo "Mode:              $MODE"
echo "Total requests:    $TOTAL"
echo "Successful:        $SUCCESS"
echo "Failed:            $FAILED"
echo "HTTP 5xx errors:   $SERVER_ERRORS"
echo "Connection errors: $CONNECTION_ERRORS"
echo "Error rate:        $ERROR_RATE%"
echo "======================================="

if [[ "$MODE" == "normal" && "$FAILED" -gt 0 ]]; then
    echo "FAIL: Requests failed during normal operation."
    exit 1
fi

echo "Load test completed."

