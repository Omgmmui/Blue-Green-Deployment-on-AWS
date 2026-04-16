#!/bin/bash
set -e

echo "=== Install: Installing application ==="
DEPLOY_DIR="/var/www/html"
APP_USER="www-data"
APP_GROUP="www-data"

echo "Setting permissions..."
chown -R $APP_USER:$APP_GROUP $DEPLOY_DIR 2>/dev/null || true
chmod -R 755 $DEPLOY_DIR

echo "Application installed"
