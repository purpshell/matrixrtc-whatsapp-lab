#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"
SINCE="${SINCE:-30m}"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT_DIR="diagnostics/$STAMP"
mkdir -p "$OUT_DIR"

run() {
	name="$1"
	shift
	{ printf '$'; printf ' %s' "$@"; printf '\n\n'; "$@" 2>&1 || true; } >"$OUT_DIR/$name"
}

run git-status git status --short --branch
run docker-ps docker compose ps
run health-wellknown curl -kfsS https://localhost/.well-known/matrix/client
run health-synapse curl -kfsS https://localhost/_matrix/client/versions
run bridge docker logs --since "$SINCE" element-call-bridge
run jwt docker logs --since "$SINCE" element-call-jwt
run livekit docker logs --since "$SINCE" element-call-livekit
run synapse docker logs --since "$SINCE" element-local-synapse
run proxy docker logs --since "$SINCE" element-call-proxy

if [ -f data/bridge/element-whatsapp.db ]; then
	run calls sqlite3 data/bridge/element-whatsapp.db \
		"select wa_call_id,direction,media_kind,state,datetime(created_ts,'unixepoch'),end_reason,last_error from whatsapp_matrixrtc_call order by created_ts desc limit 50;"
fi

tarball="diagnostics/call-debug-$STAMP.tar.gz"
tar -czf "$tarball" -C diagnostics "$STAMP"
printf '%s\n' "$tarball"
