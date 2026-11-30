# Contributing

Thanks for helping! This project is beginner-friendly, so please ask questions in an issue if anything is unclear.

## Ground rules
1. **No fake data in production code.** Simulated sensors exist only for development and tests, and are always labelled.
2. **Be honest about data quality.** Heart rate is always shown with its source (live, delayed or simulated). Missing readings stay missing: never interpolate or invent them.
3. **Privacy first.** No analytics, no network calls without the user's explicit opt-in, and no new permissions without a clear reason in the PR.
4. **Tests come with logic.** Algorithms such as zones, recovery, GPS filtering and route matching need unit tests.
5. Device-specific behaviour (Bluetooth, GPS, background, audio) must be checked on a real phone and logged in [docs/DEVICE_TESTING.md](docs/DEVICE_TESTING.md).

## Workflow
1. Open or comment on an issue first for anything bigger than a small fix.
2. Fork the repo, then create a branch: `feat/short-description` or `fix/short-description`.
3. Before pushing, run:
   ```bash
   dart format lib test
   flutter analyze
   flutter test
   ```
4. Open a pull request using the template. CI must be green.

## Code layout
Each feature lives in `lib/features/<name>/` with `data/` (repositories, device services), `domain/` (pure Dart logic) and `presentation/` (widgets). Screens never talk to the database or Bluetooth directly. They go through repositories and services provided by Riverpod (`lib/app/providers.dart`).

## Commit messages
Use short, imperative messages, e.g. `Add HR zone hysteresis`. One logical change per commit.
