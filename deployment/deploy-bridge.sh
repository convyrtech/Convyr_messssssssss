#!/bin/bash
# Convyr Messenger — Telegram Bridge Deploy Script
# Run on VPS: sudo bash deploy-bridge.sh
# Prerequisites: Phase 1 deployed and running, .env updated with TELEGRAM_API_ID/HASH

set -euo pipefail

DEPLOY_DIR="/opt/convyr"
BRIDGE_DIR="$DEPLOY_DIR/mautrix-telegram"

echo "=== Convyr: Telegram Bridge Deploy ==="

# 1. Check root
if [ "$EUID" -ne 0 ]; then
  echo "Run as root: sudo bash deploy-bridge.sh"
  exit 1
fi

# 2. Source environment
echo "[1/7] Loading environment..."
if [ ! -f "$DEPLOY_DIR/.env" ]; then
  echo "ERROR: No .env file at $DEPLOY_DIR/.env"
  exit 1
fi
set -a
source "$DEPLOY_DIR/.env"
set +a

# Verify telegram credentials exist
if [ -z "${TELEGRAM_API_ID:-}" ] || [ -z "${TELEGRAM_API_HASH:-}" ]; then
  echo "ERROR: TELEGRAM_API_ID and TELEGRAM_API_HASH must be set in .env"
  exit 1
fi

# 3. Create bridge database
echo "[2/7] Creating bridge database..."
POSTGRES_CONTAINER=$(docker ps -q -f name=postgres)
if [ -z "$POSTGRES_CONTAINER" ]; then
  echo "ERROR: PostgreSQL container not running"
  exit 1
fi
docker exec "$POSTGRES_CONTAINER" \
  psql -U "$POSTGRES_USER" -tc \
  "SELECT 1 FROM pg_database WHERE datname='mautrix_telegram'" \
  | grep -q 1 \
  || docker exec "$POSTGRES_CONTAINER" \
    psql -U "$POSTGRES_USER" -c "CREATE DATABASE mautrix_telegram;"
echo "Database ready"

# 4. Create bridge directory
echo "[3/7] Setting up bridge directory..."
mkdir -p "$BRIDGE_DIR"

# 5. Generate default config
echo "[4/7] Generating default config..."
if [ ! -f "$BRIDGE_DIR/config.yaml" ]; then
  docker run --rm \
    -v "$BRIDGE_DIR:/data" \
    dock.mau.dev/mautrix/telegram:latest
  echo "Default config generated"
else
  echo "Config already exists, skipping generation"
fi

# 6. Patch config
echo "[5/7] Patching config..."
cd "$BRIDGE_DIR"

# Homeserver
sed -i "s|address: https://example.com|address: http://synapse:8008|" config.yaml
sed -i "s|domain: example.com|domain: prsloy.ru|" config.yaml

# Appservice
sed -i "s|address: http://localhost:29317|address: http://mautrix-telegram:29317|" config.yaml
sed -i "s|database: postgres://username:password@hostname/dbname|database: postgres://$POSTGRES_USER:$POSTGRES_PASSWORD@postgres/mautrix_telegram|" config.yaml

# Telegram API
sed -i "s|api_id: 12345|api_id: $TELEGRAM_API_ID|" config.yaml
sed -i "s|api_hash: PLACEHOLDER_API_HASH|api_hash: $TELEGRAM_API_HASH|" config.yaml

# Bridge settings
sed -i "s|federate_rooms: true|federate_rooms: false|" config.yaml

# Permissions: replace example values with our domain
sed -i 's|"public.example.com": "user"|"prsloy.ru": "full"|' config.yaml
sed -i '/"example.com": "full"/d' config.yaml
sed -i 's|"@admin:example.com": "admin"|"@paxalb:prsloy.ru": "admin"|' config.yaml

# Double puppeting (better UX — bridge acts as the Matrix user)
sed -i "s|example.com: https://example.com|prsloy.ru: http://synapse:8008|" config.yaml
sed -i "s|example.com: foobar|prsloy.ru: $SYNAPSE_REGISTRATION_SHARED_SECRET|" config.yaml

echo "Config patched"

# 7. Generate registration
echo "[6/7] Generating registration..."
if [ ! -f "$BRIDGE_DIR/registration.yaml" ]; then
  docker run --rm \
    -v "$BRIDGE_DIR:/data" \
    dock.mau.dev/mautrix/telegram:latest
  echo "Registration generated"
else
  echo "Registration already exists"
fi

# 8. Update homeserver.yaml for appservice
echo "[7/7] Updating Synapse config and restarting..."
cd "$DEPLOY_DIR"

if ! grep -q "app_service_config_files" homeserver.yaml; then
  cat >> homeserver.yaml << 'EOF'

# Bridges (appservices)
app_service_config_files:
  - /data/mautrix-telegram-registration.yaml
EOF
  echo "Added appservice config to homeserver.yaml"
else
  echo "Appservice config already in homeserver.yaml"
fi

# 9. Start/restart services
docker compose up -d
sleep 3
docker compose restart synapse

echo ""
echo "=== Telegram Bridge deployed ==="
echo ""
echo "Verify:"
echo "  docker compose logs mautrix-telegram --tail 20"
echo ""
echo "Usage (any user on prsloy.ru):"
echo "  1. Open Element: https://chat.prsloy.ru"
echo "  2. Start chat with @telegrambot:prsloy.ru"
echo "  3. Send: !tg login"
echo "  4. Enter phone number, then code from Telegram"
echo "  5. Your Telegram chats appear as Matrix rooms"
echo ""
