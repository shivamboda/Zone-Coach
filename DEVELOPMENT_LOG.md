# Development Log

## 2026-11-30 — Milestone 1: foundation
**Done**
- Flutter 3.47.5 project (Android + iOS), package `io.github.shivamboda.stride_companion`.
- Design system (tokens, light/dark theme, StatTile/SectionCard/EmptyState/StatusBadge). Uses system fonts, so the app makes no network calls.
- Navigation: Home · GhostLap · Run · Recovery · History tabs + Settings.
- Drift database (runs, GPS points, HR samples, recovery sessions, routes, settings) with a sync-ready schema. Foreign keys are enforced.
- Riverpod DI, repositories, logging plus global error capture.
- Settings: theme, delete all data, licences.
- 20 automated tests pass (formatters, DB/repositories, widget smoke tests). `flutter analyze` is clean.
- Open-source docs, issue/PR templates, GitHub Actions CI (Android debug APK + unsigned iOS build).
- Dependency choices: dropped `sqlite3_flutter_libs` (end-of-life, replaced by `drift_flutter`) and `google_fonts` (runtime downloads).

**Known issues**
- **Not yet built or run on a device:** this PC has Java 8 only, and Android builds need JDK 17+. Android cmdline-tools and licences are missing (see `flutter doctor`).
- CI has not run yet (no GitHub repo).
- Run tab shows "Not available yet": recording arrives in M2. This is a deliberate placeholder, clearly labelled.

**Next**
- Install Android Studio (bundles a JDK and SDK tools), then run on the S24 Ultra.
- Create the private GitHub repo and push, then confirm CI is green.
- Then Milestone 2: core run infrastructure.

## 2026-11-30 — Phase 1: research & feasibility
**Done**
- Researched Fitbit Air integration, Android/iOS background limits, the Flutter package landscape and the sync options.
- Wrote `docs/FEASIBILITY_REPORT.md`, `docs/DEVICE_TESTING.md` (Milestone 0 checklist) and `DECISIONS.md`.

**Key findings**
- Live HR only via the Air's "Share heart rate" (BLE Heart Rate Profile). Health Connect/HealthKit are about 3 h delayed. The Fitbit Web API was shut down on 2 Nov 2026.
- GhostLap doesn't depend on the Air at all.

**Known issues / unknowns**
- Air BLE bonding, timeout, connection limit and update interval are unverified (Q3, Q4).
- iOS install path depends on the Apple account decision (Q1).

**Decision update:** zero budget (D10, D11). Android first. iOS is compiled in CI only, untested on device.

**Earlier device test imported:** on the S24 Ultra, nRF Connect confirmed the standard HR service (0x180D/0x2A37 NOTIFY) and live bpm streaming. The locked screen, duration, interval and bonding remain untested.

**Device test run 2 (S24 Ultra):** no bonding prompt (the band vibrates), streams with the screen locked, stable over a 5-min walk, values match Google Health live. Milestone 0 is considered done for Android. The remaining unknowns move to M2 prototype logging.

**Next**
- Milestone 0: run the nRF Connect checklist on the S24 Ultra and iPhone 11.
- Then Milestone 1: project foundation.
