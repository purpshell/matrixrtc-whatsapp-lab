ARG ELEMENT_WEB_IMAGE=vectorim/element-web:v1.12.23
FROM ${ELEMENT_WEB_IMAGE}

USER root

RUN set -eu; \
    asset="$(find /app/widgets/element-call/assets -maxdepth 1 -type f -name 'index-*.js' | head -n 1)"; \
    test -n "$asset"; \
    test "$(grep -o 'videoCodec:`vp8`,videoEncoding:HZ.h720.encoding,backupCodec:{codec:`vp8`' "$asset" | wc -l | tr -d ' ')" = "1"; \
    sed -i 's/videoCodec:`vp8`,videoEncoding:HZ.h720.encoding,backupCodec:{codec:`vp8`/videoCodec:`h264`,videoEncoding:HZ.h720.encoding,backupCodec:{codec:`h264`/' "$asset"; \
    test "$(grep -o 'videoCodec:`h264`,videoEncoding:HZ.h720.encoding,backupCodec:{codec:`h264`' "$asset" | wc -l | tr -d ' ')" = "1"; \
    asset_name="$(basename "$asset")"; \
    sed -i "s|src=\"./assets/$asset_name\"|src=\"./assets/$asset_name?codec=h264\"|" /app/widgets/element-call/index.html; \
    grep -q "$asset_name?codec=h264" /app/widgets/element-call/index.html

USER nginx
