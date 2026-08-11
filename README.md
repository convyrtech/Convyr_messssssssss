# Convyr Messenger

Matrix-based мессенджер на собственной инфраструктуре. Self-hosted, E2EE, анти-censorship по дизайну.

## Архитектура

```
matrix.prsloy.ru          → Synapse (homeserver)
chat.prsloy.ru            → Element Web (клиент)
livekit.prsloy.ru         → LiveKit SFU (звонки MatrixRTC)
prsloy.ru                 → well-known / редирект
```

Стек: Synapse, Element, mautrix-telegram (bridge), LiveKit + lk-jwt-service, PostgreSQL, Caddy.

## Развёртывание

### Phase 1 — Core (Synapse + Element + DB)

```bash
cd deployment
export DEPLOY_SSH_HOST="your.server.ip"
export DEPLOY_SSH_PASSWORD="your_password"

# Тест доступа
python3 ssh_test.py

# Полный деплой (Docker, Caddy, Synapse, Element)
./deploy.sh
```

После деплоя:
1. Сгенерируй `secrets.env` на сервере из шаблона `secrets.env` (см. шаг 4 в `deploy.sh`)
2. Установи `TELEGRAM_API_ID` и `TELEGRAM_API_HASH` в `.env`

### Phase 2 — Telegram bridge

```bash
export TELEGRAM_API_ID="your_id"
export TELEGRAM_API_HASH="your_hash"
export POSTGRES_PASSWORD="your_pg_password"
./deploy-bridge.sh
```

### Phase 3 — Звонки (MatrixRTC)

```bash
export LIVEKIT_KEY="your_key"
export LIVEKIT_SECRET="your_secret"
./deploy-calls.sh
```

## Структура проекта

```
deployment/
├── backup.sh              # Бэкап данных Synapse/Postgres
├── deploy.sh              # Phase 1: устанавка на чистый сервер
├── deploy-bridge.sh       # Phase 2: mautrix-telegram (Telegram ↔ Matrix)
├── deploy-calls.sh        # Phase 3: LiveKit + lk-jwt-service
├── docker-compose.yml     # Все сервисы: postgres, synapse, element, livekit, caddy, bridge
├── homeserver.yaml.template   # Synapse config template (envsubst)
├── livekit.yaml.template      # LiveKit config template
├── patch_config.py            # SSH-based патч конфига bridge (raw socket, не Paramiko)
├── ssh_test.py                # Тест SSH соединения
├── caddy/Caddyfile            # Reverse proxy + TLS + security headers
├── element/config.json        # Element Web branding + homeserver config
└── well-known/matrix/         # Matrix discovery (client + server)
```

## Секреты

НЕ коммитятся. Генерируются на сервере / передаются через env:
- `DEPLOY_SSH_HOST`, `DEPLOY_SSH_USER`, `DEPLOY_SSH_PASSWORD`
- `TELEGRAM_API_ID`, `TELEGRAM_API_HASH` — из https://my.telegram.org
- `POSTGRES_PASSWORD`, `SYNAPSE_*` — шаблонами envsubst
- `LIVEKIT_KEY`, `LIVEKIT_SECRET` — генерируются в deploy-calls.sh
- `*_signing.key`, `postgres_data/`, `synapse_data/`, `caddy_data/`, `mautrix-telegram/`, `backups/` — исключены

Смотри `deployment/.gitignore`.

## Документация

CLAUDE.md — project rules, MCP tools, anti-hallucination checklist.
