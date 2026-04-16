#!/bin/bash
set -e

echo "=== AfterInstall: Post-installation tasks ==="
DEPLOY_DIR="/var/www/html"

if [ -f "$DEPLOY_DIR/config.php" ]; then
    echo "Setting config permissions..."
    chmod 600 $DEPLOY_DIR/config.php 2>/dev/null || true
fi

if [ -d "$DEPLOY_DIR/storage" ]; then
    chmod -R 775 $DEPLOY_DIR/storage 2>/dev/null || true
fi

echo "Post-installation tasks completed"
