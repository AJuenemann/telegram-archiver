#!/usr/bin/env bash
# Stops the Telegram Archive stack reliably and frees its port.
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$PROJECT_DIR"

ENV_FILE="$PROJECT_DIR/.env"
VIEWER_PORT="8081"
if [[ -f "$ENV_FILE" ]]; then
    host_port="$(grep -E '^VIEWER_HOST_PORT=' "$ENV_FILE" | tail -n1 | cut -d= -f2-)"
    legacy_port="$(grep -E '^VIEWER_PORT=' "$ENV_FILE" | tail -n1 | cut -d= -f2-)"
    if [[ -n "$host_port" ]]; then
        VIEWER_PORT="$host_port"
    elif [[ -n "$legacy_port" ]]; then
        VIEWER_PORT="$legacy_port"
    fi
fi

log() { printf '[stop] %s\n' "$1"; }

log "Stopping containers..."
docker compose down --remove-orphans

for legacy_name in telegram-backup telegram-viewer; do
    if docker ps -a --format '{{.Names}}' | grep -Fxq "$legacy_name"; then
        legacy_image="$(docker inspect --format '{{.Config.Image}}' "$legacy_name" 2>/dev/null || true)"
        case "$legacy_image" in
            drumsergio/telegram-archive* )
                docker rm -f "$legacy_name" >/dev/null 2>&1 || true
                ;;
        esac
    fi
done

port_pids() {
    lsof -ti "tcp:${VIEWER_PORT}" -sTCP:LISTEN 2>/dev/null || true
}

if [[ -n "$(port_pids)" ]]; then
    echo "[stop] WARNING: Port ${VIEWER_PORT} is still in use by another process (not touched):" >&2
    lsof -i "tcp:${VIEWER_PORT}" -sTCP:LISTEN >&2 || true
else
    log "Port ${VIEWER_PORT} is free."
fi

log "Done."
