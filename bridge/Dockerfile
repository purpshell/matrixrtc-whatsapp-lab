FROM alpine/git:2.52.0 AS source

ARG BRIDGE_REPOSITORY=https://github.com/mautrix/whatsapp.git
ARG BRIDGE_REF=rajeh/calls
RUN git clone --depth 1 --branch "$BRIDGE_REF" "$BRIDGE_REPOSITORY" /src

FROM golang:1-alpine3.23 AS builder

RUN apk add --no-cache \
    build-base \
    ca-certificates \
    git \
    olm-dev \
    opus-dev \
    opusfile-dev \
    soxr-dev \
    su-exec

COPY --from=source /src /build
WORKDIR /build
RUN ./build.sh

FROM alpine:3.23

ENV UID=1337 \
    GID=1337

RUN apk add --no-cache \
    bash \
    ca-certificates \
    curl \
    ffmpeg \
    jq \
    lottieconverter \
    olm \
    opus \
    opusfile \
    soxr \
    su-exec \
    yq-go

COPY --from=builder /build/mautrix-whatsapp /usr/bin/mautrix-whatsapp
COPY --from=builder /build/docker-run.sh /docker-run.sh
VOLUME /data

CMD ["/docker-run.sh"]
