# Contributing to ARTI Health

Thank you for contributing! Follow these guidelines to keep the codebase clean, testable, and secure.

## Development Workflow

1. **Branch from `main`** using a short descriptive branch name (e.g., `feat/hydration-goal-alerts`, `fix/workout-session-race`).
2. **Keep commits small and focused**: pair every feature or bug fix with automated tests that verify the behavior.
3. **Never commit secrets**:
   - Do not commit `.env`, `backend_node/.env`, API keys, or Firebase credentials.
   - Use `.env.example` / `backend_node/.env.example` and `--dart-define` for configuration.
4. **Follow code modularity & error-handling conventions**:
   - Keep seed/catalog partitions modular (`lib/data/catalog/`, `assets/data/theseus_food_catalog.json`, `assets/data/food_catalog_extended.json`).
   - Log errors with `AppLogger` (Dart) or Pino (`backend_node/src/logger.ts`) and surface friendly messages via `ErrorFormatter`.
5. **Dependency maintenance cadence**:
   - Run `npm run audit:deps` and `npm --prefix backend_node run audit:deps` monthly and inspect `flutter pub outdated` before release tags.

## Required Pre-PR Checks

```bash
dart format --output=none --set-exit-if-changed lib test
flutter analyze
flutter test --coverage
npm run coverage:check
npm --prefix backend_node run lint && npm --prefix backend_node run typecheck && npm --prefix backend_node run test:coverage
```

For UI or API changes, also run the Playwright & E2E suites:

```bash
flutter build web
npm run test:all
```
