#!/bin/sh
set -eu

ROOT="$(CDPATH= cd -- "$(dirname -- "$0")/.." && pwd)"
cd "$ROOT"
set -a
. ./.env
set +a

BASE_URL="${BASE_URL:-https://localhost}"
BOT_TOKEN="${BOT_TOKEN:-$(yq '.as_token' data/bridge/registration.yaml)}"

curl_json() {
	attempt=0
	while :; do
		body="$(mktemp)"
		status="$(curl -ksS -o "$body" -w '%{http_code}' "$@" || true)"
		case "$status" in
		2??)
			cat "$body"
			rm -f "$body"
			return 0
			;;
		429)
			attempt=$((attempt + 1))
			[ "$attempt" -lt 10 ] || return 1
			retry_ms="$(jq -r '.retry_after_ms // 1000' "$body")"
			rm -f "$body"
			sleep "$(((retry_ms + 999) / 1000))"
			;;
		*)
			cat "$body" >&2
			rm -f "$body"
			return 1
			;;
		esac
	done
}

login_payload="$(jq -cn --arg user "$MATRIX_ADMIN_USER" --arg password "$MATRIX_ADMIN_PASSWORD" \
	'{type:"m.login.password",identifier:{type:"m.id.user",user:$user},password:$password}')"
ADMIN_TOKEN="$(curl_json -X POST -H 'Content-Type: application/json' --data "$login_payload" \
	"$BASE_URL/_matrix/client/v3/login" | jq -r '.access_token // empty')"
[ -n "$ADMIN_TOKEN" ] || { echo "failed to log in Matrix admin" >&2; exit 1; }

rooms="$(curl_json -H "Authorization: Bearer $ADMIN_TOKEN" \
	"$BASE_URL/_matrix/client/v3/joined_rooms" | jq -r '.joined_rooms[]')"

for room in $rooms; do
	room_path="$(printf '%s' "$room" | jq -sRr @uri)"
	current="$(curl_json -H "Authorization: Bearer $ADMIN_TOKEN" \
		"$BASE_URL/_matrix/client/v3/rooms/$room_path/state/m.room.power_levels" || true)"
	[ -n "$current" ] || continue
	updated="$(printf '%s' "$current" | jq --arg admin "$MATRIX_ADMIN_MXID" --arg bot "$MATRIX_BOT_MXID" '
		.events = (.events // {}) |
		.users = (.users // {}) |
		.events["org.matrix.msc4143.rtc.member"] = 0 |
		.events["m.call.member"] = 0 |
		.events["org.matrix.msc3401.call"] = 0 |
		.events["org.matrix.msc3401.call.member"] = 0 |
		.events["org.matrix.msc4075.rtc.notification"] = 0 |
		.events["org.matrix.msc4075.call.notify"] = 0 |
		.events["org.matrix.msc4310.rtc.decline"] = 0 |
		.users[$admin] = 100 |
		.users[$bot] = ((.users[$bot] // 100) | if . < 100 then 100 else . end)
	')"
	if curl_json -X PUT \
		-H "Authorization: Bearer $ADMIN_TOKEN" \
		-H 'Content-Type: application/json' \
		--data "$updated" \
		"$BASE_URL/_matrix/client/v3/rooms/$room_path/state/m.room.power_levels" >/dev/null 2>&1; then
		:
	else
		curl_json -X PUT \
			-H "Authorization: Bearer $BOT_TOKEN" \
			-H 'Content-Type: application/json' \
			--data "$updated" \
			"$BASE_URL/_matrix/client/v3/rooms/$room_path/state/m.room.power_levels" >/dev/null
	fi
	echo "granted call permissions in $room"
done
