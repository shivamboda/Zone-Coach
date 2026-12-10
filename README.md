# Zone Coach

An open-source, privacy-first running companion that **talks to you through your earbuds**, for **any watch, band or strap that shares heart rate over Bluetooth**: WHOOP, Garmin, Polar, COROS, Fitbit Air, chest straps and more.

> ⚠️ **Beta.** Run recording, Zone Coach, the Recovery Tracker and GhostLap are built. Run recording and live heart rate (Google Fitbit Air) are tested on a Samsung Galaxy S24 Ultra. The other features are covered by automated tests and are being tested on real runs. Progress: [DEVELOPMENT_LOG.md](DEVELOPMENT_LOG.md).

## Features (all built; on-device testing in progress)
- **Zone coaching**: spoken cues keep you in your chosen heart-rate zone, with smoothing and cooldowns so it doesn't nag.
- **Heart Rate Recovery Tracker**: measures how far your heart rate drops 1 and 2 minutes after a hard effort, and tracks it over time.
- **GhostLap**: race your previous run on the same route, with updates in your earbuds every 500 m.

## How it gets your heart rate
Zone Coach connects straight to your wearable using the standard Bluetooth Heart Rate profile, the same one gym machines use. No account or cloud API is involved. Most devices need sharing turned on first:

| Device | How |
|---|---|
| Chest straps and armbands (Polar, Garmin HRM, Wahoo, COROS, Coospo…) | Share automatically when worn |
| WHOOP | WHOOP app → device settings → **Heart Rate Broadcast** |
| Garmin watches | **Broadcast Heart Rate** on the watch |
| Google Fitbit Air | Google Health app → **Connections → Fitbit Air → Share heart rate** (turn on **Always visible**) |
| Fitbit Charge 6 and newer trackers | Heart-rate sharing on the tracker |
| Polar, COROS, Suunto, Amazfit watches | **Heart rate broadcast / share** in the watch settings |
| Apple Watch, Galaxy Watch, Pixel Watch | Need a heart-rate broadcast app on the watch |

Only Fitbit Air has been tested so far. Health Connect and Apple Health receive data minutes to hours late, so they can't be used for live coaching. Details: [docs/FEASIBILITY_REPORT.md](docs/FEASIBILITY_REPORT.md).

## Platform status
| Platform | Status |
|---|---|
| Android | Primary target. Tested on a Samsung Galaxy S24 Ultra. |
| iOS | Builds in CI (unsigned). **Not tested on a device yet.** |

## Privacy
Everything stays on your phone. There is no account and no analytics. See [PRIVACY.md](PRIVACY.md).

## Build it yourself
Requirements: [Flutter](https://docs.flutter.dev/get-started/install) (stable channel), JDK 17+, and the Android SDK. iOS builds need macOS with Xcode.

```bash
git clone <this repo>
cd <repo folder>
flutter pub get
flutter test          # run the automated tests
flutter run           # with an Android phone connected over USB
```

If you change files in `lib/core/database/`, regenerate the database code:

```bash
dart run build_runner build
```

## Project layout
```
lib/app/            app widget, navigation, dependency injection
lib/core/           design system, database, logging, utilities
lib/features/       one folder per feature (dashboard, run_session, ghostlap, recovery, history, settings)
test/               automated tests (mirrors lib/)
docs/               feasibility report, device test log
```
Decisions and open questions: [DECISIONS.md](DECISIONS.md). Progress: [DEVELOPMENT_LOG.md](DEVELOPMENT_LOG.md).

## Contributing
Contributions are welcome. Please read [CONTRIBUTING.md](CONTRIBUTING.md) and our [Code of Conduct](CODE_OF_CONDUCT.md).

## Voice
Run announcements use a natural voice pre-rendered with the open-source [Kokoro](https://huggingface.co/hexgrad/Kokoro-82M) model (Apache-2.0), via [kokoro-onnx](https://github.com/thewh1teagle/kokoro-onnx). Only the small audio clips ship with the app; the model runs on a developer PC. To add phrases or a different voice, see [`tools/voice_pack/generate.py`](tools/voice_pack/generate.py). The app has no other voice: every announcement is built from clips, and a test checks that every phrase, across all realistic numbers, has one.

## Licence
[MIT](LICENSE). Not affiliated with any device maker. Fitbit is a trademark of Google LLC; WHOOP, Garmin, Polar, COROS, Suunto, Amazfit and Apple Watch are trademarks of their owners.
