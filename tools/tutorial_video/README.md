# Tester tutorial video

A ~40 s vertical (1080×1920) motion-graphics tutorial for beta testers, made
with [Remotion](https://www.remotion.dev) (free for individuals). The voice is
the app's own Kokoro voice; music and sound effects are synthesised, so there
is nothing to license.

## Make it

```bash
# 1. App screenshots with sample data (from the repo root, PowerShell)
$env:SCREENSHOTS='1'; $env:THEME='dark'; $env:SENSOR_NAME='Your tracker'
flutter test test/screenshots --update-goldens

# 2. Assets, voice-over and sounds (needs tools/voice_pack set up)
cd tools/tutorial_video
npm install
bash prepare.sh

# 3. Preview or render
npm run studio      # live preview in the browser
npm run render      # -> out/zone-coach-tutorial.mp4
```

## Edit it

- Words: `script.json`, then `bash prepare.sh` (re-times everything).
- Scenes: `src/scenes.tsx`. Animations are keyed to spoken words with
  `wordAt(scene, word)`, so they stay in sync when the script changes.
- Captions, phone mockup, spotlight, tap ripples: `src/components.tsx`.
- Sounds: `gen_sfx.py` (effects, music bed); volumes in `src/Tutorial.tsx`.
