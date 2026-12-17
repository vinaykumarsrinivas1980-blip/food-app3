# ARTI Health & ESP32 Smart Dev Board

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?logo=flutter&logoColor=white)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.x-0175C2?logo=dart&logoColor=white)](https://dart.dev)
[![Node.js](https://img.shields.io/badge/Backend-Express%20%2B%20Node%2022-339933?logo=nodedotjs&logoColor=white)](https://nodejs.org)
[![Hardware](https://img.shields.io/badge/Hardware-ESP32%20DevBoard%20%2B%20MAX30102%20%2B%20MPU6050-00979D?logo=espressif&logoColor=white)](https://www.espressif.com/)

An AI-powered Health & Nutrition Tracking platform built with Flutter, a Node.js/Express nutrition proxy backend, and real-time **ESP32 BLE telemetry** (**MAX30102 + MPU6050**). Includes guest-mode exploration, **AI Meal Vision & Text Portion Scanner**, **30-Day Activity & Nutrition Logs**, and **Hydration Analytics**.

---

## Key Features

| Feature | Description |
| :--- | :--- |
| **AI Meal Vision & Text Scanner** | Snap photos of meals or enter dish descriptions + portion weights (grams) to estimate calories and macros (Protein, Carbs, Fat) with Roboflow + Gemini fallback and offline food-catalog matching. |
| **ESP32 Dev Board BLE Sync** | Real-time BLE telemetry with **MAX30102** (BPM/SpO2) and **MPU6050** (step counter), plus a built-in Demo Simulator mode. |
| **30-Day Historical Calendar** | Interactive date history retaining activity, steps, workouts, weight, and meal logs with local persistence (`SharedPreferences`) and optional Firebase sync. |
| **Hydration & Macro Analytics** | Quick-add water intake (`+200ml`, `+500ml`, `+1L`), macro breakdowns, and gamified XP/badge progress. |
| **Structured Logging & Safe Defaults** | JSON-structured client (`AppLogger`) and backend logging, secret redaction, input sanitization, and graceful guest/offline startup when API keys are omitted. |

---

## System Architecture

```mermaid
sequenceDiagram
    autonumber
    actor User
    participant App as Flutter App (Web / Mobile)
    participant API as Express Proxy (backend_node)
    participant AI as Roboflow / Gemini Vision
    participant Band as ESP32 BLE (MAX30102 + MPU6050)
    participant Store as Local Storage / Optional Firebase

    User->>App: Scan Meal Photo or Enter Text + Grams
    alt Meal Image via Backend Proxy
        App->>API: POST /analyze-meal (multipart image)
        API->>AI: Invoke Roboflow workflow (fallback: Gemini Vision)
        AI-->>API: Structured meal JSON
        API-->>App: Calories, macros & detected items
    else Offline / Text Portion Entry
        App->>App: Match local food catalog & portion formula
    end
    App->>Store: Persist compressed thumbnail & macro log

    loop Continuous BLE Telemetry
        Band->>App: Broadcast HR, SpO2 & Steps
        App->>Store: Update activity & daily step totals
    end
```

---

## Environment Variables

Secrets are never committed to source control. Copy the example files and inject credentials at runtime or via `--dart-define`:

### Flutter Client (`.env.example`)

| Variable | Required | Description |
| :--- | :--- | :--- |
| `GEMINI_API_KEY` | Optional | Enables direct Gemini meal vision & AI coach queries (`--dart-define=GEMINI_API_KEY=...`). Falls back cleanly when omitted. |
| `FOOD_VISION_API_BASE_URL` | Optional | Base URL for food vision backend (default `""`; Docker web uses `/api`). |
| `FIREBASE_PROJECT_ID`, `FIREBASE_*_API_KEY`, `FIREBASE_*_APP_ID`, `FIREBASE_MESSAGING_SENDER_ID` | Optional | Enables Firebase Auth & Firestore profile sync via `--dart-define`. When omitted, the app runs in Guest/Local mode. |
| `FLUTTER_ROOT`, `PUB_CACHE`, `LOCALAPPDATA` | Optional | Host SDK/cache path overrides for `tests/support/sync-web-fonts.mjs` (auto-detected when omitted). |
| `MIN_DART_COVERAGE` | Optional | Minimum Dart line coverage percentage enforced by `npm run coverage:check` (default `80`). |
| `ENABLE_LOCAL_AUTH_DEMO` | Optional | Set `true` via `--dart-define` only for local QA demo sign-in testing without Firebase. |

### Node.js Backend (`backend_node/.env.example`)

| Variable | Required | Description |
| :--- | :--- | :--- |
| `ROBOFLOW_API_KEY` | Required for `/analyze-meal` | Roboflow API key for the Indian meal nutrition workflow. |
| `GEMINI_API_KEY` | Optional | Direct Gemini Vision fallback key when Roboflow returns an error. |
| `ROBOFLOW_WORKSPACE` | Optional | Roboflow workspace slug (defaults to `vinays-workspace-qo2yi`). |
| `ROBOFLOW_WORKFLOW_ID` | Optional | Roboflow workflow ID. |
| `PORT` | Optional | Express server listening port (default `3000`). |
| `CORS_ORIGINS` (or `ALLOWED_ORIGINS`) | Optional | Comma-separated CORS origin allowlist (default `*`). |
| `MAX_FILE_SIZE_MB` | Optional | Maximum multipart meal image upload size in megabytes (default `10`). |
| `RATE_LIMIT_MAX`, `RATE_LIMIT_WINDOW_MS` | Optional | Per-IP `/analyze-meal` request limit and window (default `60` req / `60000` ms). |
| `UPSTREAM_TIMEOUT_MS`, `UPSTREAM_MAX_RETRIES` | Optional | Timeout and transient-5xx retry budget for Roboflow/Gemini calls (default `15000` ms, `1` retry). |

---

## Getting Started (Fresh Clone)

### Option 1: Docker Compose (Recommended)

Bring up both the TypeScript/Node.js backend (`:3000`) and the unprivileged Nginx Flutter Web frontend (`:8080`, proxying `/api/` to the backend) with one command:

```bash
cp backend_node/.env.example backend_node/.env
# Optionally set ROBOFLOW_API_KEY / GEMINI_API_KEY in your shell or .env
docker compose up --build
```

- Web UI: `http://localhost:8080`
- Backend Health & Metrics: `http://localhost:3000/health` and `http://localhost:3000/metrics`

### Option 2: VS Code Dev Container / GitHub Codespaces

The repository ships a pre-configured [`.devcontainer/devcontainer.json`](.devcontainer/devcontainer.json) with Node.js 22, Flutter (`stable`), Dart/Flutter/ESLint extensions, and forwarded ports (`3000`, `4173`, `8080`).

1. Open the repository in VS Code and run **Dev Containers: Reopen in Container** (or launch a GitHub Codespace).
2. Wait for `postCreateCommand` (`flutter pub get && npm ci && cd backend_node && npm ci`) to finish.
3. Build and start the TypeScript backend (`cd backend_node && npm run build && npm start`) and run `flutter run -d web-server --web-port 8080`.

### Option 3: Local Development

#### Prerequisites
- [Flutter SDK](https://docs.flutter.dev/get-started/install) (`^3.11.3` Dart SDK)
- [Node.js](https://nodejs.org/) (v22+ / v24+)

#### 1. Build & Start the TypeScript Node.js Backend
```bash
cd backend_node
cp .env.example .env
# Edit backend_node/.env with your ROBOFLOW_API_KEY (and optional GEMINI_API_KEY)
npm ci
npm run build
npm start
```

#### 2. Run the Flutter App
```bash
flutter pub get

# Guest/local mode (no keys required):
flutter run -d chrome

# With optional compile-time keys:
flutter run -d chrome --dart-define=GEMINI_API_KEY=your_key
```

---

## Backend REST API (`backend_node`)

| Method & Path | Description | Responses |
| :--- | :--- | :--- |
| `GET /` & `GET /health` | Service status, active Roboflow workspace/workflow, uptime, and configured provider flags (`roboflow`, `geminiFallback`). | `200 OK` |
| `GET /metrics` | Request, meal-analysis, fallback, and unhandled error counters plus uptime. | `200 OK` |
| `POST /analyze-meal` | Multipart image upload (`image` field, max 10 MB; JPEG/PNG/WebP/HEIC) analyzed via Roboflow with Direct Gemini Vision fallback. | `200 OK` (nutrition JSON or `is_food: false`), `400 Bad Request` (missing image / invalid MIME / malformed JSON), `413 Payload Too Large`, `500` / `502` |

---

## Testing & Verification

Run all automated checks locally before opening a pull request:

```bash
# 1. Dart static analysis & formatting
dart format --output=none --set-exit-if-changed lib test
flutter analyze

# 2. Flutter unit & widget tests with coverage gate (80% min)
flutter test --coverage
npm run coverage:check

# 3. Node.js backend lint, typecheck, build & coverage tests (80% min)
cd backend_node && npm run lint && npm run typecheck && npm run test:coverage

# 4. Full browser E2E & Playwright suite (requires built web bundle + Chromium)
flutter build web --no-web-resources-cdn
npm run sync:web-fonts
npm ci
npm run test:all
```

### Dependency & Security Maintenance Cadence
- Automated dependency updates run weekly via `.github/dependabot.yml` (npm root, `backend_node`, GitHub Actions, Docker).
- Run `npm run audit:deps`, `npm --prefix backend_node run audit:deps`, and `flutter pub outdated` monthly or before every release tag.

---

## Troubleshooting

- **Firebase or Gemini keys omitted locally**: The app starts in Guest/Local mode automatically and falls back to the offline Indian food catalog + portion estimator when `FIREBASE_*` or `GEMINI_API_KEY` are not supplied.
- **CORS blocked requests in browser**: Set `CORS_ORIGINS` (or `ALLOWED_ORIGINS`) in `backend_node/.env` to a comma-separated list including your web origin (e.g. `http://localhost:8080,http://127.0.0.1:4173`).
- **`/analyze-meal` returns `413 Payload Too Large` or `400`**: Images must be under `MAX_FILE_SIZE_MB` (default `10` MB) and match supported image MIME types (`image/jpeg`, `image/png`, `image/webp`, `image/heic`, `image/heif`).
- **Docker Compose web container healthcheck fails**: Confirm port `8080` (`WEB_PORT`) and `3000` (`PORT`) are free on the host and `backend_node/.env` exists (`cp backend_node/.env.example backend_node/.env`).
- **Playwright / E2E tests cannot launch Chromium**: Run `npx playwright install chromium --with-deps` and `npx e2e-web install chromium --with-deps`, and ensure `flutter build web` was run first.

---

## Hardware Setup: ESP32 Dev Board Wiring

- **ESP32 Dev Board** (ESP32-WROOM-32 DevKit V1)
- **MAX30102** (`0x57`) and **MPU6050** (`0x68`) sharing I2C **SDA = GPIO 21**, **SCL = GPIO 22**, **3.3V**, and **GND**.
- Firmware source: [`esp32_firmware/esp32_health_tracker.ino`](esp32_firmware/esp32_health_tracker.ino).

---

## Contributing & Changelog

- See [CONTRIBUTING.md](CONTRIBUTING.md) for development workflow, test expectations, and PR guidelines.
- See [CHANGELOG.md](CHANGELOG.md) for release history and notable changes.
