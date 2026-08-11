#!/bin/bash
# Convyr Messenger — Phase 2 Deploy Script (Voice/Video Calls)
# Prerequisites: Phase 1 deployed, DNS record for livekit.prsloy.ru added
# Run on VPS: sudo bash deploy-calls.sh

set -euo pipefail

echo "=== Convyr Messenger Phase 2: Voice/Video Calls ==="

# 1. Check root
if [ "$EUID" -ne 0 ]; then
  echo "Run as root: sudo bash deploy-calls.sh"
  exit 1
fi

DEPLOY_DIR="/opt/convyr"

# 2. Check Phase 1 is deployed
if [ ! -f "$DEPLOY_DIR/.env" ]; then
  echo "ERROR: Phase 1 not deployed. Run deploy.sh first."
  exit 1
fi

# 3. Copy updated files
echo "[1/6] Copying updated configs..."
cp docker-compose.yml "$DEPLOY_DIR/"
cp caddy/Caddyfile "$DEPLOY_DIR/caddy/"
cp well-known/matrix/client "$DEPLOY_DIR/well-known/matrix/"
cp well-known/matrix/server "$DEPLOY_DIR/well-known/matrix/"
cp livekit.yaml.template "$DEPLOY_DIR/"

# 4. Check LiveKit env vars in .env
echo "[2/6] Checking LiveKit secrets..."
if ! grep -q "LIVEKIT_KEY" "$DEPLOY_DIR/.env"; then
  echo ""
  echo "LiveKit secrets not found in .env. Adding them now..."
  echo "" >> "$DEPLOY_DIR/.env"
  echo "# LiveKit (Phase 2 — Calls)" >> "$DEPLOY_DIR/.env"
  echo "LIVEKIT_KEY=convyr" >> "$DEPLOY_DIR/.env"
  LIVEKIT_SECRET=$(openssl rand -hex 32)
  echo "LIVEKIT_SECRET=$LIVEKIT_SECRET" >> "$DEPLOY_DIR/.env"
  echo "LiveKit secrets generated and added to .env"
fi

# Auto-detect server IP for LiveKit config
if ! grep -q "SERVER_IP" "$DEPLOY_DIR/.env"; then
  SERVER_IP=$(curl -s --max-time 5 ifconfig.me || hostname -I | awk '{print $1}')
  echo "SERVER_IP=$SERVER_IP" >> "$DEPLOY_DIR/.env"
  echo "Server IP auto-detected: $SERVER_IP"
fi

# 5. Generate livekit.yaml from template
echo "[3/6] Generating livekit.yaml from template..."
set -a
source "$DEPLOY_DIR/.env"
set +a

envsubst < "$DEPLOY_DIR/livekit.yaml.template" > "$DEPLOY_DIR/livekit.yaml"
chmod 600 "$DEPLOY_DIR/livekit.yaml"
rm "$DEPLOY_DIR/livekit.yaml.template"
echo "livekit.yaml generated with secrets injected"

# 6. Regenerate homeserver.yaml with new settings
echo "[4/6] Updating homeserver.yaml..."
if [ -f homeserver.yaml.template ]; then
  cp homeserver.yaml.template "$DEPLOY_DIR/"
  envsubst < "$DEPLOY_DIR/homeserver.yaml.template" > "$DEPLOY_DIR/homeserver.yaml"
  chmod 600 "$DEPLOY_DIR/homeserver.yaml"
  rm "$DEPLOY_DIR/homeserver.yaml.template"
  echo "homeserver.yaml regenerated with MatrixRTC settings"
else
  echo "WARNING: homeserver.yaml.template not found. Update homeserver.yaml manually."
fi

# 7. Firewall
echo "[5/6] Opening firewall ports for LiveKit..."
ufw allow 7881/tcp comment "LiveKit ICE/TCP"
ufw allow 7882/udp comment "LiveKit WebRTC UDP mux"
echo "Ports 7881/tcp and 7882/udp opened"

# 8. Restart services
echo "[6/6] Restarting services..."
cd "$DEPLOY_DIR"
docker compose pull livekit lk-jwt-service
docker compose up -d

echo ""
echo "=== Phase 2 Deploy Complete ==="
echo ""
echo "Services status:"
docker compose ps
echo ""
echo "Checklist:"
echo "  1. DNS: livekit.prsloy.ru → A → $(curl -s ifconfig.me || echo 'YOUR_SERVER_IP')"
echo "  2. Wait for Caddy to get TLS cert (~30 sec)"
echo "  3. Test: open chat.prsloy.ru → start a call"
echo ""
echo "Troubleshooting:"
echo "  docker compose logs livekit --tail 50"
echo "  docker compose logs lk-jwt-service --tail 50"
echo "  docker compose logs synapse --tail 50 | grep -i rtc"
echo "  curl -s https://livekit.prsloy.ru/livekit/jwt/healthz"
echo ""
