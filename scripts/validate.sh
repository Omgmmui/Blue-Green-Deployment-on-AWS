#!/bin/bash
set -e

echo "=== ValidateService: Running validation ==="
DEPLOYMENT_ID=$(cat /tmp/codedeploy_deployment_id 2>/dev/null || echo "unknown")
HEALTH_CHECK_URL="http://localhost/health"
MAX_RETRIES=30
RETRY_INTERVAL=10

echo "Deployment ID: $DEPLOYMENT_ID"
echo "Running validation checks..."

check_endpoint() {
    local url=$1
    local retries=0
    while [ $retries -lt $MAX_RETRIES ]; do
        HTTP_CODE=$(curl -s -o /dev/null -w "%{http_code}" $url 2>/dev/null || echo "000")
        if [ "$HTTP_CODE" = "200" ]; then
            echo "✓ Health check passed (HTTP $HTTP_CODE)"
            return 0
        fi
        retries=$((retries + 1))
        echo "Health check attempt $retries/$MAX_RETRIES failed (HTTP $HTTP_CODE), retrying..."
        sleep $RETRY_INTERVAL
    done
    echo "✗ Health check failed after $MAX_RETRIES attempts"
    return 1
}

if check_endpoint "$HEALTH_CHECK_URL"; then
    echo "=== Validation Successful ==="
    exit 0
else
    echo "=== Validation Failed ==="
    exit 1
fi
