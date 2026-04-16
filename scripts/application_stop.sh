#!/bin/bash
set -e

echo "=== ApplicationStop: Stopping existing application ==="
SERVICE_NAME="apache2"
if command -v systemctl &> /dev/null; then
    systemctl stop $SERVICE_NAME || true
elif command -v service &> /dev/null; then
    service $SERVICE_NAME stop || true
fi
echo "Application stopped successfully"
