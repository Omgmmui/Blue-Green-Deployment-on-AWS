#!/bin/bash
set -e

echo "=== BeforeInstall: Preparing environment ==="
DEPLOY_DIR="/var/www/html"
BACKUP_DIR="/var/www/html.backup"

if [ -d "$DEPLOY_DIR" ]; then
    echo "Backing up existing application..."
    rm -rf $BACKUP_DIR
    cp -r $DEPLOY_DIR $BACKUP_DIR
fi

mkdir -p $DEPLOY_DIR
echo "Environment prepared"
