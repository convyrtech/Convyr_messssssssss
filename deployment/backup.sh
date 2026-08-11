#!/bin/bash
# Convyr Messenger — Backup Script
# Add to cron: 0 */6 * * * /opt/convyr/backup.sh

set -euo pipefail

BACKUP_DIR="/opt/convyr/backups"
KEEP_DAYS=7

mkdir -p "$BACKUP_DIR"

TIMESTAMP=$(date +%Y%m%d_%H%M)

# PostgreSQL dump
echo "Backing up PostgreSQL..."
docker exec $(docker ps -q -f name=postgres) \
  pg_dump -U synapse synapse | gzip > "$BACKUP_DIR/db_${TIMESTAMP}.sql.gz"

# Signing key (critical — copy once)
if [ ! -f "$BACKUP_DIR/prsloy.ru.signing.key" ]; then
  cp /opt/convyr/prsloy.ru.signing.key "$BACKUP_DIR/"
  echo "Signing key backed up"
fi

# Clean old backups
find "$BACKUP_DIR" -name "db_*.sql.gz" -mtime +${KEEP_DAYS} -delete

echo "Backup complete: $BACKUP_DIR/db_${TIMESTAMP}.sql.gz"
