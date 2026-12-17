# syntax=docker/dockerfile:1.7

# ---------------------------------------------------------------------------
# Stage 1: build the Flutter web app (WebAssembly target)
# ---------------------------------------------------------------------------
ARG FLUTTER_VERSION=3.41.9

FROM debian:bookworm-slim AS builder
ARG FLUTTER_VERSION

ENV DEBIAN_FRONTEND=noninteractive \
    FLUTTER_HOME=/opt/flutter \
    PUB_CACHE=/root/.pub-cache \
    PATH=/opt/flutter/bin:/root/.pub-cache/bin:$PATH

RUN apt-get update \
 && apt-get install -y --no-install-recommends \
      ca-certificates curl git unzip xz-utils zip \
 && rm -rf /var/lib/apt/lists/*

# Flutter SDK straight from GitHub, pinned to a release tag.
RUN git clone --depth 1 --branch "${FLUTTER_VERSION}" \
      https://github.com/flutter/flutter.git "${FLUTTER_HOME}" \
 && git config --global --add safe.directory "${FLUTTER_HOME}" \
 && flutter config --no-analytics --enable-web \
 && flutter precache --web \
 && flutter --version

WORKDIR /app

# Resolve dependencies first so this layer is cached while sources change.
COPY pubspec.yaml pubspec.lock ./
RUN --mount=type=cache,target=/root/.pub-cache \
    flutter pub get

COPY . .

ARG API_BASE_URL
ARG FIREBASE_API_KEY
ARG FIREBASE_AUTH_BASE_URL=https://identitytoolkit.googleapis.com/v1
ARG FIREBASE_TOKEN_BASE_URL=https://securetoken.googleapis.com/v1
ARG APP_ENV=""

RUN --mount=type=cache,target=/root/.pub-cache \
    if [ -z "${API_BASE_URL}" ]; then echo "API_BASE_URL build arg is required" >&2; exit 1; fi \
 && if [ -z "${FIREBASE_API_KEY}" ]; then echo "FIREBASE_API_KEY build arg is required" >&2; exit 1; fi \
 && flutter pub get \
 && dart run intl_utils:generate \
 && flutter build web --release --wasm \
      --dart-define=API_BASE_URL="${API_BASE_URL}" \
      --dart-define=FIREBASE_API_KEY="${FIREBASE_API_KEY}" \
      --dart-define=FIREBASE_AUTH_BASE_URL="${FIREBASE_AUTH_BASE_URL}" \
      --dart-define=FIREBASE_TOKEN_BASE_URL="${FIREBASE_TOKEN_BASE_URL}" \
      --dart-define=APP_ENV="${APP_ENV}"

# ---------------------------------------------------------------------------
# Stage 2: serve the static bundle with Caddy
# ---------------------------------------------------------------------------
FROM caddy:2-alpine AS runtime

COPY docker/Caddyfile /etc/caddy/Caddyfile
COPY --from=builder /app/build/web /srv

EXPOSE 8000
