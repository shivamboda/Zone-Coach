Prompt for making a tutorial video in the same style as the Zone Coach one. Replace the [brackets].

---

Make a 30–45 second vertical (1080×1920, 30 fps) tutorial video for my app [APP NAME], made entirely in code with Remotion (React). It's for [WHO: e.g. beta testers who've never seen the app] and should show them what the app does and how to start using it.

**About the app:** [one or two lines: what it is, who it's for, the problem it solves].
**The flow to show, in order:** [e.g. 1. sign in, 2. create your first X, 3. the main feature in action, 4. the result screen, 5. one extra feature].
**Brand:** background [HEX], accent [HEX], font [NAME, or "the app's font"]. Use the accent sparingly: headline keywords, highlights, buttons.

**Script and voice**
- Write a short script first: 8 scenes or fewer, one or two short sentences each, plain spoken English, about 100–130 words in total. Show it to me before building anything.
- Make the voice-over with a free, offline TTS model (Kokoro via kokoro-onnx, voice af_heart, speed ~1.08). Render each line on its own so every line has an exact start and end time, and save the per-word timings to a JSON file. For words the TTS would read wrong (brand names in capitals), keep a separate "say" spelling.
- Normalise the voice to about −0.3 dB peak so it's loud on phone speakers.

**Visuals**
- Use real screenshots of the app with realistic sample data, no personal data and no debug banners. Show them inside a clean phone mockup (rounded bezel, punch-hole camera, soft shadow).
- Each scene: a short headline at the top (3–5 words, slams in word by word, with one keyword in the accent colour), the phone in the middle, and captions at the bottom.
- Point at UI with a spotlight (dim everything except the element, accent-coloured ring) and a finger-tap ripple on buttons.
- Every animation is keyed to the spoken word it belongs to (e.g. a chip pops in exactly when its name is said), using a `wordAt(scene, word)` helper, so the timing stays right when the script changes.
- Add one or two custom motion graphics where a screenshot would be boring (e.g. items flying in, a number counting, a path drawing itself).
- Transitions: quick accent-coloured flashes and spring-based zoom and blur. Nothing slow or floaty.
- Background: dark, with a slowly drifting accent glow and a faint moving grid.
- Ending: something the viewer should do (e.g. "Tell us: your phone + what broke"), then the logo and a sign-off line.

**Captions**
- Word by word, at most ~5 words on screen at a time, in a dark rounded pill near the bottom. The word being spoken is in the accent colour and lifts slightly; words not yet spoken are dimmed.

**Sound**
- Synthesise all sound effects in code so nothing needs a licence: a whoosh on scene changes, pops when cards or chips appear, clicks on taps, an impact on big moments. Add a very quiet music bed (soft kick, off-beat hats, slow pad) under the voice, or leave it out if it sounds cheap.

**Process**
- Put everything in one folder (`tools/tutorial_video`), with a `prepare` script that copies the screenshots and fonts and regenerates the voice and sounds, and a README.
- Before the full render, render still frames at key moments and check them for overlapping text, things off-screen and wrong timing. Fix those, then render the MP4 (H.264, CRF 18) and check the audio levels.
