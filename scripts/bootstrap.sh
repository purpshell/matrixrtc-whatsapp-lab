#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

for command in curl docker jq openssl yq; do
	command -v "$command" >/dev/null 2>&1 || {
		echo "missing required command: $command" >&2
		exit 1
	}
done

if [ ! -f .env ]; then
	cp .env.example .env
fi
set -a
. ./.env
set +a

mkdir -p data/bridge data/certs data/livekit data/postgres data/synapse diagnostics/meowcaller logs

if [ ! -f data/certs/localhost.pem ] || [ ! -f data/certs/localhost-key.pem ]; then
	openssl req -x509 -nodes -newkey rsa:2048 -days 3650 \
		-keyout data/certs/localhost-key.pem \
		-out data/certs/localhost.pem \
		-subj /CN=localhost \
		-addext 'subjectAltName=DNS:localhost,IP:127.0.0.1'
fi

node_ip="${LIVEKIT_NODE_IP:-auto}"
if [ "$node_ip" = auto ]; then
	if command -v ipconfig >/dev/null 2>&1; then
		interface="$(route -n get default 2>/dev/null | awk '/interface:/{print $2; exit}')"
		node_ip="$(ipconfig getifaddr "$interface" 2>/dev/null || true)"
	else
		node_ip="$(hostname -I 2>/dev/null | awk '{print $1}')"
	fi
	[ -n "$node_ip" ] || node_ip=127.0.0.1
fi

sed \
	-e "s/__LIVEKIT_NODE_IP__/$node_ip/g" \
	-e "s/__LIVEKIT_KEY__/${LIVEKIT_KEY}/g" \
	-e "s/__LIVEKIT_SECRET__/${LIVEKIT_SECRET}/g" \
	config/livekit/livekit.example.yaml >data/livekit/livekit.yaml

docker compose build bridge element-web

if [ ! -f data/bridge/config.yaml ]; then
	docker run --rm --entrypoint /usr/bin/mautrix-whatsapp \
		-v "$ROOT/data/bridge:/data" \
		"${BRIDGE_IMAGE}" -c /data/config.yaml -e

	yq -i '
		.homeserver.address = "http://synapse:8008" |
		.homeserver.domain = "localhost" |
		.appservice.address = "http://bridge:29318" |
		.appservice.hostname = "0.0.0.0" |
		.appservice.port = 29318 |
		.database.uri = "file:/data/element-whatsapp.db?_txlock=immediate" |
		.bridge.permissions.localhost = "user" |
		.bridge.permissions."@admin:localhost" = "admin" |
		.network.voip.enabled = true |
		.network.voip.matrix_surface = "matrixrtc_livekit" |
		.network.voip.incoming_policy = "ring" |
		.network.voip.matrixrtc.livekit_service_url = "https://localhost:8448/livekit/jwt" |
		.network.voip.matrixrtc.require_livekit_focus = true |
		.network.voip.diagnostics.enable_meowcaller_diagnostics = false |
		.network.voip.diagnostics.media_trace_dir = "/diagnostics/meowcaller"
	' data/bridge/config.yaml
fi

if [ ! -f data/bridge/registration.yaml ]; then
	docker run --rm --entrypoint /usr/bin/mautrix-whatsapp \
		-v "$ROOT/data/bridge:/data" \
		"${BRIDGE_IMAGE}" -g -c /data/config.yaml -r /data/registration.yaml
fi
yq -i '.url = "http://bridge:29318"' data/bridge/registration.yaml

if [ ! -f data/synapse/homeserver.yaml ]; then
	docker run --rm \
		-e SYNAPSE_SERVER_NAME=localhost \
		-e SYNAPSE_REPORT_STATS=no \
		-v "$ROOT/data/synapse:/data" \
		matrixdotorg/synapse:v1.156.0 generate

	yq -i '
		.public_baseurl = "https://localhost/" |
		.database = {
			"name": "psycopg2",
			"args": {
				"user": "synapse",
				"password": "synapse",
				"database": "synapse",
				"host": "postgres",
				"cp_min": 5,
				"cp_max": 10
			}
		} |
		.app_service_config_files = ["/registration/whatsapp.yaml"] |
		.experimental_features.msc3266_enabled = true |
		.experimental_features.msc4222_enabled = true |
		.experimental_features.msc4143_enabled = true |
		.listeners[0].x_forwarded = true
	' data/synapse/homeserver.yaml
fi

echo "prepared MatrixRTC lab with LiveKit node IP $node_ip"
