# Development Log

## 2026-12-20 — Tester feedback: bottom bar on a Pixel 7a
- Tabs only took taps on a 24 dp strip (the icon), on every phone. Now the whole bar, 88 dp with the gesture inset, plus the raised bubble (D43).
- Home bubble merged with the volt Start a run card: gap ring around the bubble, card moved above This week.
- Screenshot test takes `SIZE=411x914`. Build 1.0.0+18.
- The card up there was a long reach, so Start a run is now pinned above the tab bar (D44). A Settings row no longer overflows at 360 dp. Build 1.0.0+19.

## 2026-12-18 — Recovery redesigned as one screen
- Three Opus design reviews, combined into D36. New `recovery_check_card.dart` (usual, comparable checks, card shared with the run summary).
- Mid-run Recovery test button removed (controller API kept). "Skip the recovery check?" dialog on Done/Skip.
- Build 1.0.0+10.
- Outdoor checks note if the runner walked (GPS, D37). Database v5. Build 1.0.0+11.
- Recovery screen redrawn without sentences (D38). Build 1.0.0+12.
- New animated bottom bar with live-run pulse (D39). Build 1.0.0+13.
- Bubble drops into the bar during a run (D40). Build 1.0.0+14.
- During a run: no dot on the Run icon; a top-edge line marks the open tab, thin pulse ring. Build 1.0.0+15.
- Start button grows into the run screen (D41). Build 1.0.0+16.
- Finish grows the summary out of Hold to finish; count-up; recovery curve draws itself (D42). Build 1.0.0+17.

## 2026-12-18 — Recovery: percentages and an automatic check
- Drops shown as % of start too, tests compared by starting zone (D34). Database v4 (`recovery_sessions.start_zone`).
- Automatic 2-minute recovery check after a hard finish (D35). New clips `rec_start_after_run`, `rec_rose`.
- Answered: average heart rate is the true mean of every reading, not an estimate. The repeated 147/115 come from repeated sessions (elliptical vs walking).
- Build 1.0.0+9.

## 2026-12-16 — Audit fixes
- **First Start hung on a fresh install** (Android 13+): the notification and location questions were asked at once, Android cancelled one, and the location plugin never answered. Now asked one after the other, location first.
- **Delete all data** is refused while recording, and closes a finished run left open. "Run not found" has a Done button.
- **Sensor never connects:** said aloud after 45 s ("No heart rate yet…"), or after 5 s if Bluetooth is off. "Heart rate connected." when it arrives.
- **Sensor messages:** one per cause (Bluetooth off, not allowed, not sharing, can't reach it, connection lost). "Connection lost" only after a connection. Retries at most 8 s apart until the first connection. A device that isn't sharing is now retried.
- **Zone Coach** backs off (D31), **GhostLap** picks the right route (D32), **no cloud backup** (D33).
- New clips: `hr_none`, `hr_bluetooth_off`, `hr_found`, `ghost_stopped`. Build 1.0.0+8.

## 2026-12-11 — Tester feedback: sharing and mid-run zone change
- Share a run as an image (D30): `lib/features/run_session/presentation/share/`. Four themes, transparent "Clear". Previews render with the screenshot test (`12_share_*`). Not yet tried on the phone (share sheet, Instagram).
- Change zone mid-run by holding the zone bar (D29). New clips `zone_changed_1..5` and `coach_off`.
- Build 1.0.0+5 (tester APK versionCode 2005).
- Tried on the S24: share sheet opens with the image; hold-to-change works with the Fitbit Air (tap does nothing). Fixed: the zone sheet opened under the tab bar and hid "Coach off"; it now uses the root navigator.
- "Sensor details" on run summaries is now debug builds only (tester request). Build 1.0.0+6.
- Clear looked black when shared: the PNG is transparent (test checks alpha), but WhatsApp re-encodes to JPEG and Instagram's share-to-story fills black. Added **Save** (gal package) to Pictures/Zone Coach as PNG; checked on the S24 that the saved file is RGBA with a transparent background. Build 1.0.0+7.

## 2026-12-10 — Tester APK and tutorial video
- Tester builds: `flutter build apk --release --split-per-abi`, then share `app-arm64-v8a-release.apk` (49 MB, renamed `ZoneCoach-beta.apk`); the universal APK (91 MB) is the fallback for 32-bit phones. Split builds get versionCode 2000 + build number (arm64 = 2001), so keep building testers' APKs this way: a universal build (versionCode 1) would not install over them. Still signed with this PC's debug key until Play release signing is set up.
- Installed the tester APK over the S24 build: data kept, app opens.
- Tutorial video for testers in `tools/tutorial_video` (Remotion, Kokoro voice, word-timed captions).
- "Get set up" checklist on Home for new users (D27); first-launch screens render with `FIRST_RUN=1` in the screenshot test. Build 1.0.0+3 (tester APK versionCode 2003): the age step asks for age in a sheet on Home.
- One-time welcome screen on a fresh install (D28). Build 1.0.0+4 (tester APK versionCode 2004).

## 2026-12-09 — Elliptical and walk review (first cue logs)
- 8 Dec elliptical (Treadmill mode, zone 3 = 134–153, 2.00 km typed): HR every second, in zone from about 1:40 to the recovery test, max 154, 880 of 1018 s in zone. The cue log shows only the 5- and 10-minute praise, which is right. The recovery test held the run clock as designed (moving 15:06, elapsed 17:17) and left the run paused; active test 153 → 133 → 118 (−20, −35). A "below zone" cue during the test was logged as muted.
- 6 Dec walk (Outdoor, zone 2, 1.02 km, 12:18): real GPS (about 5 m), walking speed on Route 1. "Below zone" at 3:00, 4:01 and 5:01 while HR climbed 108 → 114, back in zone 2 at 5:31, then steady 115–123. GhostLap raced the 6:22/km run: 3:28 to about 6 minutes behind, HR 21–53 lower, all in the natural voice.
- A 2-second accidental start on 6 Dec was deleted from its summary screen, but its cue log stayed: the summary and "unfinished run" deletes bypassed the controller. Cue logs are now deleted in `RunRecorder.delete`.
- New (D21): Indoor mode with treadmill, elliptical or bike. Elliptical and bike sessions are workouts (no pace, optional distance, kept out of running km). The 8 Dec session can be relabelled from its summary.
- Reading data off the phone: release builds are not debuggable, so `run-as` fails. Installing the debug APK over the release (same signing key) keeps the data and makes it readable; the release build was then reinstalled.

## 2026-12-04 — First treadmill run review
- 4 Dec treadmill run (17:03, 2.00 km typed in at the finish, zone 3 target = 134–153): HR every second with no gaps, no GPS points, moving time = elapsed (no auto-pause indoors), as designed.
- HR went to 157–161 in minutes 1–3, then held zone 3 from 3:39 to about 14:00 (697 of 1011 s in zone). Passive recovery test at 14:57: 155 → 120 → 108 (−35, −47), complete; zone cues stayed quiet during it.
- Coach replay: "ease off" at 1:18, reminder at 2:18, then "try walking" at 3:18 although HR had dropped 159 → 155 and was level, 20 s before it was back in zone. The falling-trend check needed HR still dropping over the last 20 s; a level stretch on the way down now counts as "coming down". Replay now says "Heart rate is coming down. Hold this pace." at 3:18.
- Runner did not notice the 3:18 walk cue (listening to Spotify) but heard "back in zone", the 5-minute praise and the recovery result, so playback did not hang. The cue opened with the same "Still above your zone" as the reminder before it; it now starts "Time for a walk break". Added a per-run cue log and a 25 s playback watchdog (D20).
- Runner feedback: the recovery test's 2 minutes standing counted as run time and lowered average pace (treadmill run: 17:03 incl. test, about 14:57 before it). The test now holds the run clock and leaves the run paused (D20). The 4 Dec run's saved totals are unchanged.

## 2026-12-03 — Walk review, one natural voice
- 2 Dec walk (0.8 km, 10 min, zone 2 target): coach gave two "pick it up" cues while walking below zone, "ease off" when a jog took HR to 154, then "coming down" and "back in zone 2" at 6:21. Behaved as designed.
- GhostLap auto-raced the 6:22/km run: 143 s, 198 s and 288 s behind. At 750 m the HR difference (46 bpm) had no clip, so the sentence used the phone's robotic TTS. Fixed by D19: TTS removed, clips for long gaps and HR differences up to 120, walking paces to 30 min/km, coverage test over all phrase builders.

## 2026-12-02 — First real-run review, GhostLap fix, treadmill mode
- Reviewed the 1 Dec run over USB: HR every second (gaps only during manual pauses), GPS ~6 m, active recovery test complete (176 → 158 → 136).
- Bug: GhostLap never linked two runs of the same loop (1.6 vs 2.0 km) because of the ±15 % length rule. Relaxed (D16), best = pace, one-off backfill links older runs.
- Bug: Recovery tab opened on Passive while the only test was Active, so it looked empty. Now opens on the latest test's type.
- New: Treadmill mode (D17). Outdoor/Treadmill switch on the Run tab, HR + time live screen, distance entered at the finish, schema v2 (`runs.indoor`).
- Runner confirmed hearing many "slow down" cues; slowed only 10–15 s each time. Coach now explains the lag and adapts its reminders (D18). Replaying the 1 Dec HR through the new coach: one walk suggestion at 5:28, "coming down" three times, back in zone at 14:18.

## 2026-11-30 — Milestones 4 & 5: Recovery Tracker and GhostLap (code complete, awaiting run tests)
**Recovery Tracker**
- Method: start HR = peak of the last 10 s; 60/120 s = median of readings within ±3 s; missing data is never filled in; incomplete tests are excluded from trends. Active and passive tests are kept separate.
- In-run "Recovery test" button → passive/active → countdown panel, 1-minute call-out, spoken result. Zone cues pause during the test.
- Recovery tab: latest result vs average, personal bests, trend chart (fl_chart), week/month/all-time averages, list. Detail screen: HR curve over the test vs personal best.

**GhostLap**
- Route matching: start within 150 m, length within ±15 % (using the filtered run distance), ≥ 85 % of points within a 35 m corridor *in both directions*. Tolerates GPS noise and a ~20 m sideways shift.
- Routes are created automatically when two runs match; later runs join them.
- Ghost alignment by distance covered (time-at-distance interpolation), so GPS drift largely cancels.
- Live: auto-detects the route after 300 m (or races a run picked in Route details), says the gap and heart-rate difference every 250/500/1000 m, and announces a "new personal best on this route". Live ghost card on screen.
- Routes tab with route shapes drawn from GPS (no map service), route detail with attempts ranked, PB, rename, "Race your best" / race any attempt.
- Settings: on/off, best vs last, interval, which comparisons to speak.
- ~900 new natural-voice clips.

**Known gaps**
- Route matching runs after each run; with many long runs it may take a few seconds (fine for now).
- Saved-run splits use wall-clock time (pauses lengthen a split).
- No map tiles (deliberate: privacy and zero cost).

## 2026-11-30 — Milestone 3: Zone Coach (code complete, awaiting run test)
**Done**
- Zones: 5 zones as % of max HR. Max from a measured value, or the Tanaka estimate from age (labelled "estimated").
- Coaching engine: time-weighted smoothing (5 s), ±3 bpm hysteresis, 15 s dwell before speaking, reminders at most once a minute, no "pick it up" in the first 3 min, praise every 5 min in zone, and silence on stale data. 14 unit tests.
- Natural-voice clips for all coach phrases (26 new).
- UI: zones setup screen (age / max HR, zone table), target-zone chips on the Run screen, a live zone bar with the target outlined, a screen glow in the current zone's colour, and time-in-zones on the run summary.
- 100 automated tests pass.

**Not yet verified on device:** cue timing and wording on a real run.
**Later:** cadence-lock detection (the Air sometimes reads step rate), heart-rate-reserve (Karvonen) zones.

## 2026-11-30 — Voice quality and visual redesign
**Voice:** the robotic sound came from Samsung's TTS engine (the phone default). The app now prefers Google's engine when installed and picks the best offline English voice (device region → UK → US). Network voices are never used. Settings → Voice lets you audition voices, switch engine and set speed. Not yet confirmed by ear on device.
**Design:** a "volt" lime accent on calm dark neutrals, heavier display type, a Home hero with a 7-day bar chart and a "Ready to run?" card, a big breathing START button, a live screen with a pulse-synced heart, a state-tinted glow and hold-to-finish (pocket-safe), a summary with hero distance, stat cards and split bars (fastest highlighted), and history grouped by month. Checked by screenshot on the S24 (Home, Run).
**Auto-pause:** off by default, opt-in at 30 s (D12).

## 2026-11-30 — Milestone 2: core run infrastructure (code complete, awaiting real-run test)
**Done**
- GPS: geolocator stream (1 Hz, best accuracy). Android foreground-service notification and iOS background location keep it running with the screen locked.
- GPS filter: rejects inaccurate fixes (>25 m) and jumps (>10 m/s), ignores standing-still jitter, re-anchors after persistent jumps.
- Run tracker: distance, moving time, auto-pause (10 s still), 30 s rolling pace, km splits, HR avg/max, HR staleness (10 s), GPS quality.
- Bluetooth HR (universal_ble, standard 0x180D/0x2A37): scan, connect, auto-reconnect with back-off, plausibility checks. Simulated sensor in debug builds only, always labelled.
- Voice: device TTS with ducking. Priority queue (no overlapping speech, stale messages dropped). Announces start, km splits, HR/GPS lost and back, pause/resume, finish.
- Crash safety: samples and totals saved every 5 s in one transaction. Interrupted runs show a Save/Discard banner on next launch.
- UI: pre-run setup, live run screen, summary with splits and sensor-quality stats, sensor picker with Fitbit Air guidance, history → run details.
- 67 automated tests (simulated data only) pass. `flutter analyze` is clean.
- Dropped packages after review: flutter_foreground_task (wrong model for iOS), permission_handler, audio_session (not needed yet).
- Windows build fix: `kotlin.incremental=false` (Kotlin cache bug when project and pub cache are on different drives).

**Known issues / not yet verified on device**
- Nothing in M2 is device-verified yet. The checklist is in `docs/DEVICE_TESTING.md` (Milestone 2).
- Android 13+: the app doesn't request notification permission yet, so the "recording" notification may be hidden. Recording itself still works.
- Splits in the saved summary use wall-clock time, so a manual pause inside a km lengthens that split. Live split announcements use moving time.
- No map view (deliberate for now: map tiles would need a network service).

## 2026-11-30 — Milestone 1: foundation
**Done**
- Flutter 3.47.5 project (Android + iOS), package `io.github.shivamboda.zone_coach`.
- Design system (tokens, light/dark theme, StatTile/SectionCard/EmptyState/StatusBadge). Uses system fonts, so the app makes no network calls.
- Navigation: Home · GhostLap · Run · Recovery · History tabs + Settings.
- Drift database (runs, GPS points, HR samples, recovery sessions, routes, settings) with a sync-ready schema. Foreign keys are enforced.
- Riverpod DI, repositories, logging plus global error capture.
- Settings: theme, delete all data, licences.
- 20 automated tests pass (formatters, DB/repositories, widget smoke tests). `flutter analyze` is clean.
- Open-source docs, issue/PR templates, GitHub Actions CI (Android debug APK + unsigned iOS build).
- Dependency choices: dropped `sqlite3_flutter_libs` (end-of-life, replaced by `drift_flutter`) and `google_fonts` (runtime downloads).

**Build status**
- ✅ Local Windows build: `flutter build apk --debug` succeeds. Flutter is configured to use Android Studio's bundled JDK (`flutter config --jdk-dir`).
- ✅ CI run #1: format, analysis, generated-code check, tests and **unsigned iOS build** passed. The Android APK job was still running at the time of writing.
- Repo: github.com/shivamboda/Zone-Coach (currently **public**).

**Known issues**
- Not yet installed on the S24 Ultra (phone not connected).
- `flutter doctor` still reports missing Android cmdline-tools. This doesn't block builds; install via Android Studio → SDK Manager → SDK Tools if needed.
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
