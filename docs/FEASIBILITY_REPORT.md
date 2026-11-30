# Phase 1 Feasibility Report — Fitbit Air Running Companion

*Researched 30 November 2026. App name: **Zone Coach** (chosen later; originally the working name "Stride Companion". "Fitbit" must not be in the name because it is a Google trademark).*

Every claim below is tagged:

- **[CONFIRMED]** — stated in official Google / Android / Apple documentation.
- **[REPORTED]** — stated by reputable secondary sources (reviewers, app developers), not by Google.
- **[ASSUMPTION]** — my engineering judgement; we act on it but should verify it.
- **[UNKNOWN]** — not documented anywhere I could find; **must be tested on your devices**.

---

## 0. The one-paragraph answer

The Fitbit Air **can** give a third-party app live heart rate, but only through Google's **"Share heart rate"** feature, which makes the band act like a Bluetooth chest strap. Every other route (Health Connect, Apple Health, the Google Health API) is **delayed by minutes to hours** and is useless for live coaching. So: **Zone Coach and the Recovery Tracker depend on Bluetooth heart-rate sharing**, and **GhostLap depends only on the phone's GPS**, which makes it the safest feature. The app must work with **any standard Bluetooth heart-rate monitor**, so it stays useful if the Air's sharing proves unreliable. A few facts about the Air's broadcast are unknown, so the first milestone is a **one-evening, no-code test** using a free Bluetooth scanner app on your S24 Ultra and iPhone.

---

## 1. Fitbit Air integration — what is actually possible

### 1.1 The ten questions

| # | Question | Answer | Status |
|---|---|---|---|
| 1 | Does the Air expose HR to third-party apps? | Yes, two ways: (a) live via "Share heart rate" over Bluetooth, (b) delayed via Health Connect / Apple Health / Google Health API. | [CONFIRMED] |
| 2 | Is direct BLE access supported? | Only for the heart-rate broadcast. The Air's own sync protocol is private. Google's help page lists the Air as a device that can share live heart rate with "compatible exercise equipment and apps". | [CONFIRMED] |
| 3a | **Tested on your S24 Ultra (nRF Connect)** | The Air exposes **0x180D / 0x2A37 with NOTIFY**, and live bpm notifications arrive while Google Health stays connected. | **[DEVICE-VERIFIED]** |
| 3 | Documented BLE services/characteristics? | Google says the sharing devices are "intended to be compatible with … the Bluetooth Heart Rate Profile". That is the standard Heart Rate Service (0x180D) and Heart Rate Measurement characteristic (0x2A37). Google publishes no Air-specific GATT table. | Profile [CONFIRMED]. Exact UUIDs, bonding and security: [UNKNOWN] |
| 4 | Can apps get **live** HR? | Yes, once you turn on Share heart rate in the Google Health app. Pulsoid, FITIV and ZonePoints all work on Android and iPhone. | [CONFIRMED] feature; [REPORTED] third-party success |
| 5 | Health Connect (Android)? | Yes, but Google says data "will be delayed by approximately 3 hours". | [CONFIRMED] |
| 6 | Apple HealthKit (iOS)? | Yes, since Google Health iOS 5.05 (Aug 2026). Heart rate syncs; HRV does not. The same ~3-hour delay applies. | [CONFIRMED] delay; [REPORTED] details |
| 7 | Fitbit Web API? | **Dead.** It was shut off on 2 Nov 2026 and is replaced by the **Google Health API** (OAuth 2.0, `health.googleapis.com/v4`, about 1 s heart-rate storage resolution). Data arrives only after the phone app syncs to the cloud. It requires a backend-style OAuth client, restricted scopes and a security assessment (CASA) above 100 users. | [CONFIRMED] |
| 8 | Sync delays? | BLE sharing takes seconds. Health Connect and HealthKit take about 3 hours. The Google Health API waits for the next app sync, which is not published. | [CONFIRMED] / [UNKNOWN] for API |
| 9 | Background restrictions? | Band side: "Always visible" keeps the band broadcasting without Google Health open, at a battery cost. Phone side: see §2. | [REPORTED] / [CONFIRMED] battery warning |
| 10 | Android vs iOS differences? | Both can receive the standard BLE HR profile (Android BLE APIs / iOS CoreBluetooth). iOS has stricter background rules. | [CONFIRMED] platform APIs; [UNKNOWN] Air-specific quirks |

### 1.2 Conflicts and red flags in the evidence

1. **Is it really standard Bluetooth?** Google lists **Garmin and Technogym as "not compatible"** with the Air and Edge. One reviewer (the5krunner) claims the Air uses a "proprietary, secure" implementation that does not work with Garmin or Wahoo head units. Pulsoid, though, connects to it from a **plain Windows PC**, which suggests standard HRS. **My best guess [ASSUMPTION]:** it is the standard Heart Rate Service, but it requires **bonding/encryption**, which many bike computers do not support and phones do. That is why we test first.
2. **Does sharing stop when a workout ends?** For the Charge 6, sharing is tied to an active exercise. Reports say the broadcast "ends when the workout does". For the Air, "Always visible" is the reported workaround. **[UNKNOWN] for the Air.** This matters a lot for the Recovery Tracker.
3. **One connection at a time?** The Charge 6 allows one, and the Pixel Watch 3+ allows two. Nothing is stated for the Air. **[UNKNOWN]**. Assume **one**: if Peloton, Strava or Zwift is connected, our app will not be.
4. **Accuracy.** Reviewers report **cadence lock** (the sensor reads your step rate instead of your pulse) during treadmill running. One test measured 109 bpm on the Air against 141 bpm on a chest strap in the same minute. Stored workout HR appears to be about **one point per 5 s** [REPORTED, partly retracted after an export bug]. The live broadcast rate is **[UNKNOWN]**. Wrist optical HR also lags sudden effort changes. This is physics, not a bug.

### 1.3 Integration strategy (decided)

```
HeartRateProvider (interface)
 ├── BleHeartRateProvider      ← PRIMARY. Fitbit Air via "Share heart rate", or ANY
 │                               standard BLE HR strap (Polar H10, Garmin HRM-Dual, Coospo…)
 ├── HealthPlatformProvider    ← POST-RUN ONLY. Health Connect / HealthKit backfill,
 │                               labelled "Delayed (~3 h)". Never used for live cues.
 └── SimulatedHeartRateProvider← DEV/TEST builds only, banner shown everywhere, compiled
                                 out of release builds.
```

Every heart-rate sample carries `source` (ble / healthPlatform / simulated), `freshness` (live / delayed / simulated) and `receivedAt`. The UI always shows a source badge. If no sample has arrived in **10 s**, the reading is marked **stale**. Zone Coach then goes silent and the app says "Heart rate signal lost" once.

**Not doing:** the Google Health API. It only adds delayed data we can already get from Health Connect and HealthKit without accounts, servers or a security assessment. We can revisit this later.

---

## 2. Platform constraints (phone side)

### Android (S24 Ultra, Android 14+/One UI)
- **[CONFIRMED]** A run must be a **foreground service** with a visible notification. From Android 14, the service type must be declared: `location` (needs `FOREGROUND_SERVICE_LOCATION` and a granted location permission) plus `connectedDevice` (needs `FOREGROUND_SERVICE_CONNECTED_DEVICE` and a Bluetooth permission).
- **[CONFIRMED]** Android needs the `BLUETOOTH_SCAN` and `BLUETOOTH_CONNECT` runtime permissions. Notifications need `POST_NOTIFICATIONS` (Android 13+).
- **[CONFIRMED]** A foreground service started *while the app is visible* keeps GPS and BLE alive with the screen locked. We do **not** need "Allow all the time" background location. This is a privacy win and makes the Play review easier.
- **[REPORTED]** Samsung's battery manager ("Sleeping apps", "Adaptive battery") can still kill apps. We will detect this and show the user how to set the app to *Unrestricted*.
- TTS through earbuds uses Android audio focus "transient, may duck", so music lowers briefly.

### iOS (iPhone 11, iOS 16.4+ required by the Air)
- **[CONFIRMED]** Background modes needed: `location` (continuous GPS during a run), `bluetooth-central` (keep receiving HR notifications) and `audio` (speak while locked). The `location` mode keeps the app running. CoreBluetooth notifications are delivered in the background.
- **[CONFIRMED]** "When In Use" location permission plus `allowsBackgroundLocationUpdates` and the blue status-bar indicator are enough. "Always" is not required.
- **[ASSUMPTION, standard practice in running apps]** Speech while locked works with an `AVAudioSession` in the `playback` category with `duckOthers`. This is the #1 item to validate on your iPhone 11.
- **[CONFIRMED]** If the user force-quits the app (swipes it away), iOS stops it. No app can prevent this. We save data every few seconds, so the run is preserved up to that point and can be resumed.
- **[CONFIRMED]** Apple App Review guideline 5.1.3: HealthKit data must not be stored in iCloud. It may sync to other cloud services only with consent. This affects the login/sync feature.

### Development constraints (Windows)
- **[CONFIRMED]** Android: everything works locally on Windows.
- **[CONFIRMED]** iOS: you cannot build or install from Windows. Options:
  1. **GitHub Actions macOS runner** builds unsigned, proving the code compiles. This is free for public repos and has limited free minutes for private ones.
  2. Installing on your iPhone requires signing. Without a Mac, this realistically means a **paid Apple Developer account ($99/yr)**, plus CI signing (GitHub Actions or Codemagic) and **TestFlight**.
  3. Borrowing or renting a Mac lets you use a free Apple ID (7-day re-signing), but some capabilities (for example HealthKit) may need a paid team [UNKNOWN].
- The earlier advice ("Android first, iPhone experimental") still holds. Web/PWA limitations no longer apply: this is a native Flutter app, so there is no Web Bluetooth or HTTPS problem.

### Status of the previous conversation's blockers
| Previous blocker | Status now |
|---|---|
| 1. Spoken cues with screen locked | Solved in principle by going native (foreground service / iOS background modes). **Still must be tested on both phones.** |
| 2. Live HR from Air (outside workouts, delay, timeouts) | Partly answered (official feature exists). Duration, timeout and interval remain **[UNKNOWN] → Milestone 0 test.** |
| 3. No Bluetooth on iPhone (Safari) | **Gone.** Native CoreBluetooth works. Mac/Apple account issue remains (above). |
| 4. Wrist sensor accuracy / cadence lock | **Confirmed real risk.** Mitigations in §3.1. Do the manual pulse check. |
| 5. HTTPS for testing | **Gone** (native app). |
| 6. Unreviewed AI code / fake data | Addressed by rules: simulated provider is dev-only and labelled. Tests and CI on every change. |
| 7. Email leak on GitHub | Still applies. Do it in Milestone 1 (GitHub email privacy + "Block command line pushes that expose my email"). |

---

## 3. Feature feasibility

### 3.1 Zone Coach — **Feasible, conditional on BLE HR** (green with a chest strap, amber with the Air)
- Works with live BLE HR. It **cannot** work from Health Connect or HealthKit (3-hour delay).
- **Logic (fully unit-testable):**
  - Zones from max HR (user value, or estimated `208 − 0.7 × age` (Tanaka), clearly labelled "estimate"). Optional: heart-rate reserve (Karvonen) using resting HR.
  - Smoothing: exponential moving average over about 5 s. Samples older than 10 s are rejected.
  - **Hysteresis:** leaving a zone requires crossing the boundary by ±3 bpm. **Dwell time:** the new state must hold for 15 s before we speak.
  - **Cooldown:** at most one corrective cue per 45 s (configurable). "Back in zone" is always allowed. Milestone praise ("5 minutes in zone") follows a configurable interval.
- **Air-specific mitigations:** a "cadence lock suspected" heuristic flags sudden jumps to a value matching step cadence (from phone accelerometer/GPS pace), or HR pinned near 160–180 while pace is easy. The app then says it is unsure and does not order you to slow down. It also recommends a chest strap for interval training.

### 3.2 Heart Rate Recovery Tracker — **Feasible with BLE HR; methodology must be strict** (amber)
- **Method:** the user taps "Start recovery" (or uses a configurable auto-trigger after a hard effort). The starting HR is the **peak smoothed HR in the 10 s before the tap**. HR at 60 s and 120 s is the **median of samples within ±3 s** of each mark. HRR1 = start − HR60, HRR2 = start − HR120. The user picks **Passive** (standing/sitting) or **Active** (walk/jog), stored with the session, and trends never mix the two types.
- **Data quality:** if a mark has fewer than 2 samples in its window, the reading is stored as **missing**, never interpolated. If a stale or lost signal occurs during the test, the session is marked "incomplete" and excluded from trends and personal bests.
- **Key risk [UNKNOWN]:** if the Air stops broadcasting when you stop exercising, passive recovery tests after the run would fail. The fix is to run the recovery test **inside** the run session, before you press Stop. We design for that by default.
- Charts: history, HRR1 and HRR2 trends, weekly and monthly averages, personal bests. Copy says "training insight, not a medical measurement".
- *Optional later:* post-run backfill from Health Connect/HealthKit, labelled "Delayed / lower resolution".

### 3.3 GhostLap — **Feasible, independent of Fitbit** (green)
GPS is entirely phone-side. HR comparison is a bonus when available.

**Recording:** GPS at 1 Hz. Discard fixes with accuracy > 25 m or an implied speed above 10 m/s (unrealistic for a runner). Light smoothing (1-D Kalman on position). Distance is the sum of segments using the Haversine formula. Auto-pause when speed stays below 0.5 m/s for 5 s.

**Alignment (the important part):** we compare by **distance covered, not elapsed time or raw coordinates**. Each stored run becomes a table `distance → elapsedTime (→ HR)`. At any point in the new run (distance *d*, time *t*), the ghost's time at *d* comes from interpolating that table. Gap = `t − ghostTime(d)` seconds, and the metre gap is ghost distance at time *t* minus *d*. GPS drift slightly inflates or deflates distance, but both runs on the same route drift similarly, so errors largely cancel. For extra robustness (later), we can snap progress onto the ghost's path: project the current position onto the ghost polyline, within a 40 m corridor and only moving forward, and use that "route progress" instead of raw distance.

**Route matching:**
1. Candidate filter: start points within 150 m, total distance within ±15%.
2. Similarity: resample both routes every 25 m and compute the share of points within 35 m of the other route, in both directions. A **≥ 85 %** share means same route. (This is a simplified Hausdorff/Fréchet-style corridor test. It tolerates GPS wobble and small detours.)
3. Matching runs are grouped into **Routes**. The ghost defaults to the "last attempt" or the "personal best" (the user picks). The user can also choose any run manually.
4. Live, during the first 300 m, we auto-suggest the ghost from start position and heading. No tap needed: the app announces "Racing Tuesday's run", and the user can change the ghost on screen.

**Announcements:** every 500 m (configurable). Content types (pace gap, HR comparison, metres gap, PB alert) can be toggled individually. When the GPS is poor, the app says "GPS weak, comparison paused" rather than giving wrong numbers.

---

## 4. Recommended technology stack

| Concern | Choice | Why |
|---|---|---|
| App framework | **Flutter (stable) + Dart 3**, Material 3 + custom theme | One codebase, real native apps. Your preference. Mature. |
| State + DI | **Riverpod** (`flutter_riverpod`) | Does state management *and* dependency injection, so tests can swap real sensors for simulated ones. No `get_it` needed. |
| Navigation | **go_router** | Official, deep-link friendly. |
| Database | **Drift** + `sqlite3_flutter_libs` | Typed SQL, migrations, fast, offline. |
| BLE | **universal_ble** (BSD-3) — verify in Phase 2; fallback `flutter_blue_ultra` | `flutter_blue_plus` 2.x moved to a **non-open-source licence with build-time telemetry**. That is wrong for an MIT project. |
| GPS | **geolocator** | Maintained, supports Android foreground-service notifications and iOS background updates. |
| Run service (Android) | **flutter_foreground_task** with types `location\|connectedDevice` | Keeps the process alive with a notification, no "always" location. |
| Voice | **flutter_tts** + **audio_session** | Device TTS (offline, free). `audio_session` handles ducking, earbuds and interruptions (calls). |
| Health platforms | **health** package (Health Connect + HealthKit), Phase 5+ | Delayed backfill only. |
| Charts | **fl_chart** | Lightweight, customisable, no web view. |
| Testing | `flutter_test`, `mocktail`, Drift in-memory DB | Fast unit tests for all algorithms. |
| CI | **GitHub Actions**: Ubuntu (format, analyze, tests, Android APK) + macOS (iOS build without signing) | Free for public repos. |
| Optional sync (later) | **Supabase** (`supabase_flutter`) — see §5 | Open-source, self-hostable Postgres + Auth. |

**Rejected:** a PWA/web app (blocker list above), React Native (no advantage here), Firebase (closed-source lock-in for an open project), and any custom backend for v1.

---

## 5. Your login / multi-device sync request

This is doable, but it conflicts with the "no account, local-first" goal, so I'm designing it as **optional and opt-in**:

- **The app works fully without an account. Always.** The local database stays the source of truth.
- If the user signs in, the app syncs runs and recovery sessions to the cloud: local changes go into an "outbox" table, are pushed when online, and remote changes are pulled. Conflicts are rare (runs are immutable after saving) and are resolved with "last write wins" for settings.
- **Backend:** Supabase. It is open source and has a free tier, and community users can **point the app at their own self-hosted Supabase**, which suits a privacy-first open-source project. Row-Level Security means each user can only read their own rows.
- **Sign-in options:** email magic link plus Google, plus **Sign in with Apple**, which Apple *requires* if any social login is offered. In-app **account deletion** is mandatory for the App Store.
- **Timing:** **after v1** (Milestone 8). Sync touches every data table, so we design IDs for it from day one (UUIDs, `updatedAt`, soft-delete) and add the sync layer once the features are stable.
- **Open question for you:** who pays for the hosted server if strangers use the official build? The free tier is fine for you and early testers. See DECISIONS.md, Q2.

---

## 6. Architecture

Feature-first folders, with three layers inside each feature:

```
presentation (widgets, Riverpod controllers)   ← knows nothing about Bluetooth/SQL
      ↓ calls
domain (pure Dart: entities, use-cases, algorithms — zone engine, recovery calc, ghost aligner)
      ↓ via interfaces
data (repositories → Drift DAOs, device services: BLE, GPS, TTS, health)
```

The **run session** is the heart of the app. It runs as a state machine (`idle → acquiring → running ⇄ paused → finishing → saved`) and fans sensor streams out to:
- `RunRecorder`: writes GPS and HR samples to SQLite in batches **every 5 s** (crash-safe; an unfinished run is offered for resume or save on next launch).
- `ZoneCoach`, `RecoveryTracker`, `GhostRacer`: pure-Dart "coaches" that receive samples and emit `Announcement` events.
- `AnnouncementQueue`: priority plus de-duplication, so two coaches never talk over each other. It respects quiet periods and phone calls.

---

## 7. Proposed folder structure

```
zone_coach/
├── lib/
│   ├── main.dart / main_dev.dart        # dev flavour enables simulated sensors
│   ├── app/                             # app widget, router, theme, DI overrides
│   ├── core/
│   │   ├── design_system/               # colours, type scale, spacing, components
│   │   ├── database/                    # Drift tables, DAOs, migrations
│   │   ├── logging/  errors/  utils/
│   │   └── permissions/                 # permission flows + education screens
│   ├── sensors/
│   │   ├── heart_rate/                  # HeartRateProvider + ble/ health/ simulated/
│   │   ├── location/                    # GPS service, filters, distance
│   │   └── audio/                       # TTS, audio session, announcement queue
│   ├── features/
│   │   ├── run_session/                 # lifecycle, recorder, live run screen
│   │   ├── zone_coach/
│   │   ├── recovery/
│   │   ├── ghostlap/                    # route matching, aligner, route screens
│   │   ├── history/  dashboard/  settings/
│   │   └── sync/                        # (Milestone 8)
│   └── l10n/
├── test/                                # mirrors lib/; fixtures/ holds recorded GPS/HR traces
├── integration_test/
├── android/  ios/
├── docs/                                # this report, ARCHITECTURE.md, DEVICE_TESTING.md
├── .github/ (workflows, ISSUE_TEMPLATE, PULL_REQUEST_TEMPLATE.md)
└── README, LICENSE (MIT), CONTRIBUTING, CODE_OF_CONDUCT, SECURITY, PRIVACY, CHANGELOG,
    DEVELOPMENT_LOG.md, DECISIONS.md
```

**Navigation (5 tabs):** **Home** · **Routes** (GhostLap) · **Run** (centre, prominent) · **Recovery** · **History**. **Settings** opens from Home's top bar, because a sixth tab is too many for one thumb.

---

## 8. Biggest risks (ranked)

| # | Risk | Impact | Mitigation |
|---|---|---|---|
| 1 | Air broadcast needs bonding, drops after a workout, or allows one connection only | Zone Coach/Recovery unreliable on the Air | Milestone 0 test. Support any BLE strap. Auto-reconnect. Clear status UI. |
| 2 | Air wrist accuracy (cadence lock, lag) | Wrong coaching | Confidence heuristics, conservative cues, chest-strap recommendation, honest UI. |
| 3 | iOS speech/BLE while locked | Silent coach on iPhone | Early on-device spike (M0/M2). audio_session config. |
| 4 | iOS builds without a Mac | Can't test on iPhone | CI macOS builds. Decide on paid Apple account (Q1). |
| 5 | Samsung battery killing the service | Lost runs | Foreground service, incremental saves, resume, user guidance. |
| 6 | GPS drift under trees/buildings | Bad distance, wrong ghost gaps | Accuracy filtering, distance-based alignment, "GPS weak" honesty. |
| 7 | Google changes the Air's firmware or app behaviour | Integration breaks | Integration relies only on the standard BLE profile. Nothing private. |
| 8 | Sync scope creep | Delays v1 | Deferred to M8. Schema designed for it now. |

---

## 9. Roadmap (milestones)

Each milestone ends with tests passing, CI green, DEVELOPMENT_LOG updated and a commit.

| M | Goal | Done when | Est. |
|---|---|---|---|
| **0** | **Device truth test (no app code)** | You've run the checklist in `docs/DEVICE_TESTING.md` with nRF Connect on both phones; results logged | 1 evening |
| **1** | Foundation: Flutter project, git/GitHub (private), CI, design system, navigation shell, Drift DB, logging, permissions | App installs on S24; CI green incl. macOS build | 1–2 wk |
| **2** | Core run: GPS + filtering, distance/pace, run state machine, foreground service, incremental save + crash resume, TTS queue, HR provider (BLE + simulated) | 30-min locked-screen run on S24 records the route, speaks splits and reads Air/strap HR | 2–3 wk |
| **3** | Zone Coach | Unit tests for zones/hysteresis/cooldown; real interval run validated | 1–2 wk |
| **4** | Recovery Tracker | Calc + missing-data tests; 3 real sessions logged; charts | 1–2 wk |
| **5** | GhostLap | Matching/alignment tests on recorded fixtures; 2 real runs on same route compared live | 2–3 wk |
| **6** | Polish: dashboard, history analytics, settings, empty/error states, accessibility, themes, export/delete data | Accessibility pass; no placeholder UI | 2 wk |
| **7** | Release: signed Android build, iOS TestFlight (if Q1 = yes), docs, screenshots, v1.0 | Strangers can clone and build from README | 1 wk |
| **8** | Optional account + sync (Supabase) | Two devices see the same history; delete-account works | 2–3 wk |

iOS runs alongside each milestone via **unsigned CI builds only** (decision D10: zero budget). The app will not be installed on the iPhone 11 until a free signing route exists, such as a borrowed Mac. iOS-specific behaviour (locked-screen speech, background BLE) therefore stays **[UNKNOWN]** and is labelled that way in the README. M7 ships an Android APK via GitHub Releases. Google Play is deferred.

---

## Sources
- Google Health Help — Share real-time heart rate: https://support.google.com/fitbit/answer/14236705
- Google Health Help — Third-party connections (3-hour delay): https://support.google.com/googlehealth/answer/14236613
- Google Health API migration overview: https://developers.google.com/health/migration · data types: https://developers.google.com/health/data-types
- Android foreground service types: https://developer.android.com/develop/background-work/services/fgs/service-types
- ZonePoints (Android): https://zonepoints.app/articles/fitbit-air-live-heart-rate/ · FITIV (iOS): https://www.fitiv.com/blog/fitbit-air-live-heart-rate · Pulsoid: https://blog.pulsoid.net/post/how-to-show-heart-rate-on-stream-using-fitbit-air
- the5krunner accuracy: https://the5krunner.com/2026/06/03/fitbit-air-accuracy-sampling-rate/ · cadence lock: https://the5krunner.com/2026/05/27/fitbit-air-cadence-lock-treadmill/
- AppMatic (Google Health API dev notes): https://appmatictech.com/insights/fitbit-air-app-development-google-health-api/
- MacRumors — Fitbit → Apple Health: https://www.macrumors.com/2026/08/03/fitbit-apple-health-syncing/
- flutter_blue_plus licence: https://pub.dev/packages/flutter_blue_plus/license
