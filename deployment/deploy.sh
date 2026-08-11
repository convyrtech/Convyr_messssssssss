#!/bin/bash
# Convyr Messenger — Phase 1 Deploy Script
# Run on VPS: sudo bash deploy.sh

set -euo pipefail

echo "=== Convyr Messenger Phase 1 Deploy ==="

# 1. Check root
if [ "$EUID" -ne 0 ]; then
  echo "Run as root: sudo bash deploy.sh"
  exit 1
fi

# 2. Update system
echo "[1/9] Updating system..."
apt update && apt upgrade -y

# 3. Install Docker via apt (not curl|sh)
echo "[2/9] Installing Docker..."
if ! command -v docker &> /dev/null; then
  apt install -y ca-certificates curl gnupg
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu $(. /etc/os-release && echo "$VERSION_CODENAME") stable" > /etc/apt/sources.list.d/docker.list
  apt update
  apt install -y docker-ce docker-ce-cli containerd.io docker-compose-plugin
  systemctl enable docker
  systemctl start docker
fi

# 4. Install envsubst
echo "[3/9] Installing gettext (envsubst)..."
apt install -y gettext-base

# 5. Create swap (2 GB safety net)
echo "[4/9] Setting up swap..."
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile
  chmod 600 /swapfile
  mkswap /swapfile
  swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
  echo "Swap created: 2 GB"
else
  echo "Swap already exists"
fi

# 6. Create deployment directory
echo "[5/9] Setting up deployment..."
DEPLOY_DIR="/opt/convyr"
mkdir -p "$DEPLOY_DIR"

# Copy files (except secrets)
rsync -av --exclude='secrets.env' --exclude='*.template' --exclude='deploy.sh' ./ "$DEPLOY_DIR/"
cp homeserver.yaml.template "$DEPLOY_DIR/"
cd "$DEPLOY_DIR"

# 7. Handle secrets
echo "[6/9] Setting up secrets..."
if [ ! -f "$DEPLOY_DIR/.env" ]; then
  echo "ERROR: No .env file found at $DEPLOY_DIR/.env"
  echo "Create it manually on the server from secrets.env template."
  echo "NEVER copy secrets.env into git!"
  exit 1
fi

# Source .env for envsubst
set -a
source "$DEPLOY_DIR/.env"
set +a

# Generate homeserver.yaml from template with real secrets
envsubst < homeserver.yaml.template > homeserver.yaml
chmod 600 homeserver.yaml
rm homeserver.yaml.template
echo "homeserver.yaml generated from template with secrets injected"

# 8. Generate Synapse signing key
echo "[7/9] Generating Synapse signing key..."
if [ ! -f "$DEPLOY_DIR/prsloy.ru.signing.key" ]; then
  docker run --rm \
    -v "$DEPLOY_DIR:/data" \
    -e SYNAPSE_SERVER_NAME=prsloy.ru \
    -e SYNAPSE_REPORT_STATS=no \
    matrixdotorg/synapse:v1.126.0 generate
  echo "Signing key and log config generated"
else
  echo "Signing key already exists"
fi

# 9. Firewall
echo "[8/9] Configuring firewall..."
if command -v ufw &> /dev/null; then
  ufw allow 22/tcp
  ufw allow 80/tcp
  ufw allow 443/tcp
  ufw --force enable
  echo "UFW configured: 22, 80, 443"
fi

# 10. Start services
echo "[9/9] Starting services..."
docker compose up -d

echo ""
echo "=== Deploy complete ==="
echo ""
echo "Next steps:"
echo ""
echo "1. Point DNS to this server:"
echo "   prsloy.ru        → A → (your server IP)"
echo "   matrix.prsloy.ru → A → (your server IP)"
echo "   chat.prsloy.ru   → A → (your server IP)"
echo ""
echo "2. Wait for DNS propagation (~5-15 min)"
echo ""
echo "3. Create admin user:"
echo "   docker exec -it \$(docker ps -q -f name=synapse) register_new_matrix_user \\"
echo "     -u admin -p YOUR_PASSWORD -a -c /data/homeserver.yaml http://localhost:8008"
echo ""
echo "4. Get admin access token (login via Element Web at chat.prsloy.ru)"
echo ""
echo "5. Generate registration token for a friend:"
echo "   curl -sS -X POST 'http://localhost:8008/_synapse/admin/v1/registration_tokens/new' \\"
echo "     -H 'Authorization: Bearer ACCESS_TOKEN' \\"
echo "     -H 'Content-Type: application/json' \\"
echo "     -d '{\"uses_allowed\": 1, \"expiry_time\": '\$(( \$(date +%s) + 86400 ))'}' "
echo ""
echo "6. Friends download Element X → enter server: prsloy.ru → use token"
echo ""
