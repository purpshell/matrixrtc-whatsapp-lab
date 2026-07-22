#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"

if [ ! -f .env ] ||
	[ ! -f data/bridge/config.yaml ] ||
	[ ! -f data/bridge/registration.yaml ] ||
	[ ! -f data/certs/localhost.pem ] ||
	[ ! -f data/livekit/livekit.yaml ] ||
	[ ! -f data/synapse/homeserver.yaml ]; then
	./scripts/bootstrap.sh
fi
set -a
. ./.env
set +a

docker compose up -d

attempt=0
until curl -kfsS https://localhost/_matrix/client/versions >/dev/null 2>&1; do
	attempt=$((attempt + 1))
	if [ "$attempt" -ge 60 ]; then
		echo "Synapse did not become ready" >&2
		exit 1
	fi
	sleep 1
done

login_payload="$(jq -cn \
	--arg user "$MATRIX_ADMIN_USER" \
	--arg password "$MATRIX_ADMIN_PASSWORD" \
	'{type:"m.login.password",identifier:{type:"m.id.user",user:$user},password:$password}')"
if ! curl -kfsS -H 'Content-Type: application/json' --data "$login_payload" \
	https://localhost/_matrix/client/v3/login >/dev/null 2>&1; then
	docker exec element-local-synapse register_new_matrix_user \
		-u "$MATRIX_ADMIN_USER" -p "$MATRIX_ADMIN_PASSWORD" -a \
		-c /data/homeserver.yaml http://localhost:8008
fi

./scripts/grant-call-permissions.sh

printf 'Element Web: https://localhost or http://localhost:8081\n'
printf 'Synapse:    https://localhost/_matrix/client/versions\n'
