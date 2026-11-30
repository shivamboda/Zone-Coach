# Device Testing

Automated tests prove the logic. Only this file proves real-device behaviour. Every entry records date, device, OS version, app/firmware version and result.

## Milestone 0 — Fitbit Air broadcast test (no app code needed)

**Tool:** *nRF Connect for Mobile* (free, by Nordic Semiconductor, on Google Play and the App Store). It is a Bluetooth scanner that shows exactly what a device broadcasts.

**Setup:** Google Health app → Connections → Fitbit Air → **Share heart rate** → Get started. Test once with **Always visible OFF** and once **ON**.

| # | Test | How | Record |
|---|---|---|---|
| 1 | Is it standard HR? | In nRF Connect, Scan, find the Air, Connect. Look for **Heart Rate (0x180D)** and **Heart Rate Measurement (0x2A37)**. | Yes/No, plus a screenshot of the services list |
| 2 | Does it need bonding? | Tap the triple-arrow (notify) icon on 0x2A37. Does a pairing prompt appear? | Prompt yes/no |
| 3 | Update interval | Watch the notifications for 60 s. Roughly how often does the value change or arrive? | e.g. "every 1 s" |
| 4 | RR intervals? | Does the value show "RR interval" fields? | Yes/No |
| 5 | Works without a workout? | With no exercise started on the Air, do notifications keep coming for 10 min? | Minutes until stop |
| 6 | Long duration | During a real 45-min run with the phone in your pocket, open nRF Connect's log afterwards. Any gaps? | Gaps/disconnects |
| 7 | After workout ends | End the exercise. Does the broadcast stop? | Stops after X s / continues |
| 8 | Two apps at once | Connect nRF Connect *and* another app (e.g. Pulsoid). Do both receive? | 1 or 2 connections |
| 9 | Accuracy spot-check | At rest, then right after a hard 1-min effort: count your pulse for 15 s × 4 and compare with the shown value. | Manual vs Air bpm |

Repeat tests 1–5 on the **iPhone 11** as well.

### Results

**Run 1 — about 2026-11-24, Samsung Galaxy S24 Ultra, nRF Connect** (from an earlier chat; screenshots not kept in this repo)

| # | Result |
|---|---|
| 1 | ✅ **Standard HR confirmed.** Heart Rate service **0x180D**, with Heart Rate Measurement **0x2A37** supporting **NOTIFY**. Fitbit also exposes its own "Unknown Services", which we ignore. |
| 2 | Not recorded. It is unclear whether a pairing prompt appeared. |
| 3 | ✅ **Live values stream** (69 bpm at rest), received as notifications. The exact interval was not recorded. |
| — | ✅ Works **while Google Health stays connected** to the band. Google Health showed a "Sharing heart rate with S24 Ultra" notification. |
| 4–9 | ⏳ Not yet tested: RR intervals, without a workout, long duration / locked screen, after workout ends, two apps at once, accuracy. |

**Run 2 — 2026-11-30, Samsung Galaxy S24 Ultra, nRF Connect, "Always visible" ON**

| # | Result |
|---|---|
| 2 | ✅ **No Android pairing/bonding prompt.** The band **vibrates** on connect, and Google Health → Share heart rate lists the phone under "Connected equipment and apps" as "Sharing heart rate". To disconnect, use the app, or Google Health → select the device → Disconnect. |
| 3 | ✅ Updates look **real-time**: nRF Connect matched the Google Health app's live value. The exact interval was not counted. The prototype will measure it. |
| 4 | Not checked (RR intervals are optional beat-to-beat timing data and not needed for v1 features). The app will detect them automatically. |
| 6 (partial) | ✅ **Screen locked:** notifications kept arriving with the phone locked. |
| 6 (partial) | ✅ **5-minute walk:** no drop. A full 45-min run is still untested, so the prototype will log gaps. |
| 5, 7, 8, 9 | ⏳ Without a workout / after a workout ends / two apps at once / manual pulse accuracy: still untested. |

**Implications for the app**
- No pairing step is needed in our UI. Scan for 0x180D, connect, subscribe. We tell the user to expect a buzz on the band.
- We recommend **Always visible = ON** in onboarding, with the battery caveat.
- The connection-time stats (gaps, interval, total duration) will be recorded by the prototype in Milestone 2 instead of further manual testing.

iPhone 11: not tested (D10: no device install possible at zero budget).

## Milestone 2 — first real run (S24 Ultra)

Do this as a 15–30 minute walk or run outdoors, earbuds in, phone locked in a pocket.

| # | Test | Pass if | Result |
|---|---|---|---|
| 1 | Pick sensor | Run tab → Choose → Fitbit Air appears. Tap it, and the band buzzes on the first run start. | |
| 2 | Permissions | Start run asks for location ("While using the app") and Nearby devices. No "all the time" request. | |
| 3 | Notification | "Zone Coach is recording your run" notification appears. (May be hidden if notifications are blocked; see known issues.) | |
| 4 | Locked screen | After 10+ min locked, the timer, distance and HR kept updating. | |
| 5 | Voice | "Run started." and a split at each km through the earbuds, with music lowered, not stopped. | |
| 6 | HR status | Walk 20 m away from the phone (or take the band off) → "Heart rate signal lost." Come back → "back". | |
| 7 | Distance | Compare the total with a known route or another app. Within ±3 % is good. | |
| 8 | Summary | Sensor-quality line shows readings ~every 1 s, with few or no gaps over 10 s. | |
| 9 | Crash safety | During a short test run, swipe the app away from Recent apps. Reopen → "Unfinished run" banner → Save works. | |
| 10 | Battery | Note battery % at start/end of a 30-min run. | |

### Results — run 1, 2026-11-30 evening, S24 Ultra + Fitbit Air (Always visible on)
- ✅ 1.61 km outdoor run, 10:12 moving time, avg pace 6:22/km, 1 km split 5:59.
- ✅ **Fitbit Air live HR held for the whole run:** 607 readings, **typically every 1.0 s**, **longest gap 2.0 s**, no gaps over 10 s. Avg 162 / max 179 bpm. Answers Q3/Q4 for runs of ~10 min.
- ✅ GPS: 613 points, 8 rejected as inaccurate.
- ✅ Run saved and summary shown. Natural voice in use.
- ⏳ Still to confirm: a 30+ min run, behaviour after Google Health workout ends, accuracy vs a chest strap / manual pulse.

## Later milestones
Checklists are added here per milestone: phone call interruption, GPS tunnel, battery use per hour.
