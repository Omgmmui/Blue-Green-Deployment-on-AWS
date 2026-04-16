#!/bin/bash
set -e

echo "=== ApplicationStart: Starting application ==="
SERVICE_NAME="apache2"

if command -v systemctl &> /dev/null; then
    systemctl start $SERVICE_NAME
    systemctl enable $SERVICE_NAME
elif command -v service &> /dev/null; then
    service $SERVICE_NAME start
fi

echo "Application started successfully"
