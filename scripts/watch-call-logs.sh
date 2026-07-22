#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"
STAMP="$(date +%Y%m%d-%H%M%S)"
OUT_FILE="diagnostics/live-call-$STAMP.log"
mkdir -p diagnostics

printf 'writing %s\n' "$OUT_FILE"
printf 'started_at=%s\n' "$(date +%Y-%m-%dT%H:%M:%S%z)" >"$OUT_FILE"
trap 'kill 0 2>/dev/null || true' INT TERM EXIT

for container in element-call-bridge element-call-jwt element-call-livekit element-local-synapse element-call-proxy; do
	docker logs -f --since 1s "$container" 2>&1 |
		sed -u "s/^/[$container] /" >>"$OUT_FILE" &
done
wait
