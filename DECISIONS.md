# Decisions & Open Questions

## Decisions
| ID | Date | Decision | Reason |
|---|---|---|---|
| D1 | 2026-11-30 | Live HR comes **only** from the standard BLE Heart Rate Profile (Fitbit Air "Share heart rate" or any HR strap). | Health Connect/HealthKit are about 3 h delayed. The Fitbit Web API is shut down. |
| D2 | 2026-11-30 | Do not integrate the Google Health API in v1. | It only gives delayed data and needs OAuth, a server-side client and a CASA assessment. |
| D3 | 2026-11-30 | Flutter + Riverpod + go_router + Drift + geolocator + flutter_tts/audio_session + fl_chart. | See the report, §4. |
| D4 | 2026-11-30 | BLE via `universal_ble` (BSD-3), not `flutter_blue_plus` 2.x. | FBP 2.x has a non-OSI licence with build telemetry. |
| D5 | 2026-11-30 | GhostLap aligns by distance, not time or raw GPS. Routes match with a 25 m resample / 35 m corridor / 85 % overlap test. | Robust to GPS drift. |
| D6 | 2026-11-30 | Account and sync are **optional**, Supabase-based, delivered in Milestone 8. The schema uses UUIDs, `updatedAt` and soft-delete from day one. | Keeps the local-first promise. Avoids a later migration. |
| D7 | 2026-11-30 | Licence: MIT. | Permissive, simple, common for Flutter. |
| D8 | 2026-11-30 | The app name must not contain "Fitbit". **Final name: "Zone Coach"** (chosen by the maintainer 2026-11-30). Package/bundle ID `io.github.shivamboda.zone_coach`. | Trademark. |
| D9 | 2026-11-30 | Android uses a foreground service (`location\|connectedDevice`) and never requests "Allow all the time" location. | Privacy and easier store review. |
| D10 | 2026-11-30 | **Zero budget for now.** Android is the primary platform and is tested on the S24 Ultra. iOS code is kept working and compiled **unsigned** on the free GitHub Actions macOS runner, but is **not installed or tested on the iPhone 11**. iOS is labelled "builds, untested on device" in the README. | No Apple Developer account and no Mac. Answers Q1. |
| D11 | 2026-11-30 | No paid services anywhere. Distribution is via GitHub Releases (APK). Google Play ($25 one-off) is deferred. Sync (M8) targets the Supabase free tier or self-hosting only. | Zero budget. |
| D12 | 2026-11-30 | **Auto-pause is off by default.** It's an opt-in setting, and when on it waits 30 s of standing still. Current pace still shows `--:--` after 10 s stopped. | Maintainer's call after the first walk test: pausing at a shoelace stop is annoying. |
| D13 | 2026-11-30 | Voice: pre-rendered Kokoro (Apache-2.0) clips joined at runtime, with the phone's TTS as fallback. No on-device model. | Natural sound, small size (~20 MB for ~3,400 clips), no battery cost, offline. On-device Kokoro was too slow and buggy on phones. |
| D14 | 2026-11-30 | Charts: `fl_chart` (MIT). | Mature, no native code, covers line charts. Simple bars stay custom. |
| D15 | 2026-11-30 | GhostLap draws route shapes from GPS points, with no map tiles. | No network, no API keys, no cost, privacy. |
| D16 | 2026-12-02 | GhostLap routes: same start and two-way path overlap of at least 85 %; lengths may differ by up to 40 %. "Best" means best average pace. | A real loop run (1.6 vs 2.0 km, same streets) was rejected by the old ±15 % rule. Pace stays comparable when one run adds a section. |
| D17 | 2026-12-02 | Treadmill runs: no GPS; distance typed in from the treadmill display at the end. A low-power location stream keeps the Android foreground service alive. | Accurate without step-counter guesswork. Reuses the proven keep-alive with no new dependency. A step-based live estimate can come later. |
| D18 | 2026-12-02 | Zone Coach above-zone reminders adapt: "coming down, hold this pace" when HR has dropped 3+ bpm since the last cue and is still falling; "try walking for a minute" once per spell after 2 min above without coming down. The first cue says to give it a minute. | Runner feedback: repeated "slow down" every 60 s gave no sign that slowing was working, and heart rate lags effort by 30 s to 2 min. |
| D19 | 2026-12-03 | One voice only: the phone TTS fallback and `flutter_tts` are removed (supersedes the fallback in D13). Every phrase is built from clips; out-of-range parts are left out. Ghost gaps: exact to 4:59, then "about N minutes" to 90, then "well ahead/behind". "Pick it up!" only when 10 s to 2 min behind. | On a walk, a 46 bpm difference had no clip and the whole sentence switched to the robotic voice, which startled the runner. ~4,400 clips, ~27 MB. |
| D20 | 2026-12-04 | A recovery test holds the run clock: moving time, distance and average HR stop counting when the test starts (heart rate is still recorded); when it finishes the run is left paused for Finish or Resume; cancelling restarts the clock. Each run also keeps a cue log (`cue_logs/<runId>.txt`, app storage, newest 30) of every cue said, replaced, dropped or stalled. | Runner feedback: standing still for the 2-minute test lowered the run's average pace, and the test is normally done at the end. The cue log replaces guessing from replays when a cue was not heard. |
| D21 | 2026-12-09 | Treadmill mode becomes Indoor with a machine: treadmill, elliptical or bike (`runs.machine`, schema v3; older indoor rows are treadmill). Elliptical and bike sessions are "workouts": no pace, distance optional, and their distance stays out of running totals (weekly km, month headers); time still counts. The machine can be corrected on the summary. Voice says "Workout started/finished" and, for active recovery, "keep moving, nice and easy". | The runner used Treadmill mode on an elliptical. A machine's km estimate is not running distance, and "Run finished" and "walk easily" were wrong on it. |
| D22 | 2026-12-09 | Home "This week" shows running and machine km as two readings and two bars per day on one scale (running = accent, machines = indigo #7C8CFF dark / #6E6AE8 light, checked with the dataviz palette validator; volt is above the dark lightness band but kept as the brand accent). Tap a day for its numbers. Avg pace uses running time only. Machine icons are the runner's own artwork (assets/icons). Supersedes the "kept out of totals" part of D21 for Home. | Runner: elliptical and bike are cardio and should count, but kept apart from running. |

## Open questions
| ID | Question | Needed by |
|---|---|---|
| Q1 | ~~Pay for an Apple Developer account?~~ **Answered: no (D10).** Revisit if a Mac becomes available to borrow: a free Apple ID plus Xcode can sideload for 7 days at a time. | — |
| Q2 | Who funds a hosted sync server for public users? Options: free tier for now, self-host only, or donations. | M8 |
| Q3 | **Mostly answered on the S24 Ultra:** standard HRS, no OS bonding prompt (the band vibrates), keeps streaming with the screen locked, 5 min stable. Still open: full-run duration, behaviour after a workout ends, 1 vs 2 simultaneous connections. These will be measured by the M2 prototype. | M2 |
| Q4 | Air live update interval: looks real-time (matches Google Health). Exact interval will be measured by the M2 prototype. | M2 |
| Q5 | ~~Final app name.~~ **Answered: Zone Coach (D8).** | — |
