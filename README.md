# MatrixRTC WhatsApp Lab

A local Element Web, Synapse, LiveKit, and mautrix-whatsapp environment for testing WhatsApp calls over MatrixRTC. It builds the bridge from the `rajeh/calls` branch and uses Element Call exclusively with a LiveKit focus.

This setup is for local development. It uses self-signed TLS and development credentials and must not be exposed to the internet.

## Requirements

- Docker Desktop with Compose and Buildx
- `curl`, `jq`, `openssl`, `sqlite3`, and `yq`
- `rg` for filtered diagnostics

## Start

```sh
./scripts/bootstrap.sh
./scripts/start.sh
```

Open `https://localhost`, accept the local certificate, and sign in as `admin` with `elementadmin`. Pair WhatsApp through the bridge's normal login flow.

The persistent environment lives under the ignored `data/` directory. Call captures and collected logs live under ignored `diagnostics/`.

## Services

| Service | Address |
| --- | --- |
| Element Web | `https://localhost` or `http://localhost:8081` |
| Synapse client API | `https://localhost/_matrix/client` |
| LiveKit JWT | `https://localhost:8448/livekit/jwt` |
| LiveKit websocket | `wss://localhost:8448/livekit/sfu` |
| Bridge provisioning | `http://localhost:29318` |

`bridge-localhost` and `jwt-localhost` provide loopback forwards inside those containers. This keeps the same `localhost` MatrixRTC URLs usable by the browser, JWT service, and bridge.

The Element image keeps Element Call's stock UI and reaction picker, but prefers H.264 for video because the WhatsApp call leg passes H.264 through without transcoding.

## Reactions

Meowcaller sends and receives the six WhatsApp call reactions confirmed from captured RTC app-data: `👍 ❤️ 😂 😮 😢 🙏`. The included meowcaller web example exposes exactly those reactions.

This lab uses the stock Element Web image. Mautrix-whatsapp does not currently forward Matrix call reactions to WhatsApp, and this setup does not patch Element's reaction picker.

## Diagnostics

Follow all call-related service logs:

```sh
./scripts/watch-call-logs.sh
```

Collect a bounded support bundle:

```sh
SINCE=15m ./scripts/collect-call-logs.sh
```

Meowcaller media diagnostics are disabled in newly generated bridge configs because they can contain call keys and media. Enable `network.voip.diagnostics.enable_meowcaller_diagnostics` only for a controlled capture.

## Reset

```sh
./scripts/stop.sh
docker compose down
rm -rf data diagnostics logs
./scripts/bootstrap.sh
```
