FROM ghcr.io/cirruslabs/flutter:stable AS build

WORKDIR /app

ARG GEMINI_API_KEY=""
ARG FOOD_VISION_API_BASE_URL="/api"
ARG FIREBASE_PROJECT_ID=""
ARG FIREBASE_MESSAGING_SENDER_ID=""
ARG FIREBASE_STORAGE_BUCKET=""
ARG FIREBASE_AUTH_DOMAIN=""
ARG FIREBASE_WEB_API_KEY=""
ARG FIREBASE_WEB_APP_ID=""
ARG FIREBASE_WEB_MEASUREMENT_ID=""

COPY pubspec.yaml pubspec.lock ./
RUN flutter pub get

COPY lib ./lib
COPY web ./web
COPY assets ./assets
COPY analysis_options.yaml ./

RUN flutter build web --release --no-web-resources-cdn \
  --dart-define=GEMINI_API_KEY=${GEMINI_API_KEY} \
  --dart-define=FOOD_VISION_API_BASE_URL=${FOOD_VISION_API_BASE_URL} \
  --dart-define=FIREBASE_PROJECT_ID=${FIREBASE_PROJECT_ID} \
  --dart-define=FIREBASE_MESSAGING_SENDER_ID=${FIREBASE_MESSAGING_SENDER_ID} \
  --dart-define=FIREBASE_STORAGE_BUCKET=${FIREBASE_STORAGE_BUCKET} \
  --dart-define=FIREBASE_AUTH_DOMAIN=${FIREBASE_AUTH_DOMAIN} \
  --dart-define=FIREBASE_WEB_API_KEY=${FIREBASE_WEB_API_KEY} \
  --dart-define=FIREBASE_WEB_APP_ID=${FIREBASE_WEB_APP_ID} \
  --dart-define=FIREBASE_WEB_MEASUREMENT_ID=${FIREBASE_WEB_MEASUREMENT_ID}

FROM nginxinc/nginx-unprivileged:1.31-alpine

COPY --from=build /app/build/web /usr/share/nginx/html
COPY docker/nginx.conf /etc/nginx/conf.d/default.conf

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -qO- http://127.0.0.1:8080/ >/dev/null || exit 1
