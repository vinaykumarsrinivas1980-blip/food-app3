# Changelog

All notable changes to this project are documented in this file.

## [Unreleased]

### Security
- Removed hardcoded Gemini API keys from `lib/utils/security_utils.dart` and `lib/services/food_service.dart`.
- Replaced hardcoded Firebase credentials in `lib/firebase_options.dart` with `--dart-define` environment lookups and added graceful guest/offline fallback in `main.dart`, `AuthService`, and dashboard screens.
- Added `.env` and `backend_node/.env` rules to `.gitignore` and documented all required/optional variables in `.env.example` and `backend_node/.env.example`.

### Architecture & Code Quality
- Extracted 12,631 CSV-imported food catalog entries out of `lib/data/food_catalog_seed.dart` (213k+ LOC) into `assets/data/food_catalog_extended.json` with lazy asset loading in `FoodCatalogService.loadExtendedCatalog()`.
- Consolidated `lib/data/theseus/theseus_seed_01.dart`–`19.dart` into a single JSON asset (`assets/data/theseus_food_catalog.json`) loaded lazily via `FoodCatalogService.preloadBroadCatalog()`.
- Replaced console logging with Pino + `AsyncLocalStorage` request correlation (`X-Request-Id`), added Zod `NODE_ENV` validation, 10s graceful shutdown timers, and strict CORS/request-ID propagation in `backend_node/server.ts` and `backend_node/src/`.

### Testing, CI & Infrastructure
- Added `Dockerfile` (`nginxinc/nginx-unprivileged` web image), `backend_node/Dockerfile`, `docker/nginx.conf`, and `docker-compose.yml` for one-command containerized startup.
- Added Dart unit and widget tests (`test/theseus_catalog_asset_test.dart`, `test/auth_flow_positive_test.dart`, `test/home_and_activity_details_test.dart`, `test/services_coverage_boost_test.dart`) raising Dart line coverage above 80% (`MIN_DART_COVERAGE=80`).
- Added TypeScript Node.js backend tests (`backend_node/test/*.test.ts`) with `npm run test:coverage` (80% line gate) wired into `.github/workflows/ci.yml`.
