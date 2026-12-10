"""Render the tutorial voice-over with Kokoro and write caption timings.

Uses the same Kokoro model as the app's voice pack (tools/voice_pack).

    tools/voice_pack/.venv/Scripts/python tools/tutorial_video/gen_voice.py

Writes:
    public/voice.wav     the whole narration
    src/timeline.json    scenes, lines and per-word times (seconds)

Kokoro gives no word timestamps, so each line is rendered on its own (exact
line start/end) and word times inside a line are spread by a syllable-ish
weight. Good enough for word-by-word captions.
"""

import json
import re
from pathlib import Path

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

HERE = Path(__file__).resolve().parent
MODELS = HERE.parent / "voice_pack" / "models"
RATE = 24000
LINE_GAP_S = 0.22  # pause between lines in a scene
SCENE_GAP_S = 0.55  # pause between scenes (room for transitions)
LEAD_IN_S = 0.6  # silence before the first word
TAIL_S = 1.4  # end card hold after the last word
SILENCE = 0.01


def trim(x: np.ndarray) -> np.ndarray:
    loud = np.where(np.abs(x) > SILENCE)[0]
    return x[max(0, loud[0] - 120) : loud[-1] + 360] if len(loud) else x


def weight(word: str) -> float:
    core = re.sub(r"[^A-Za-z']", "", word) or word
    vowels = len(re.findall(r"[aeiouy]+", core.lower()))
    pause = 0.6 if re.search(r"[,.!?]$", word) else 0.0
    return max(1, vowels) + 0.15 * len(core) + pause


def main() -> None:
    spec = json.loads((HERE / "script.json").read_text(encoding="utf-8"))
    kokoro = Kokoro(str(MODELS / "kokoro-v1.0.onnx"), str(MODELS / "voices-v1.0.bin"))
    audio = [np.zeros(int(RATE * LEAD_IN_S), dtype=np.float32)]
    t = LEAD_IN_S
    scenes = []
    for si, scene in enumerate(spec["scenes"]):
        start = t
        lines = []
        for li, line in enumerate(scene["lines"]):
            # A line is text, or {"say": spoken, "show": captioned} when the
            # caption spelling would be read out wrong (e.g. WHOOP).
            say = line["say"] if isinstance(line, dict) else line
            text = line["show"] if isinstance(line, dict) else line
            samples, rate = kokoro.create(
                say, voice=spec["voice"], speed=spec["speed"], lang="en-us"
            )
            assert rate == RATE
            clip = trim(samples.astype(np.float32))
            dur = len(clip) / RATE
            words = text.split()
            ws = [weight(w) for w in words]
            total = sum(ws)
            acc = 0.0
            timed = []
            for w, k in zip(words, ws):
                timed.append({"w": w, "s": round(t + dur * acc / total, 3)})
                acc += k
            lines.append({"text": text, "start": round(t, 3), "end": round(t + dur, 3), "words": timed})
            audio.append(clip)
            t += dur
            last = li == len(scene["lines"]) - 1
            gap = 0 if last else LINE_GAP_S
            audio.append(np.zeros(int(RATE * gap), dtype=np.float32))
            t += gap
            print(f"{scene['id']:9} {dur:5.2f}s  {text}")
        gap = TAIL_S if si == len(spec["scenes"]) - 1 else SCENE_GAP_S
        audio.append(np.zeros(int(RATE * gap), dtype=np.float32))
        t += gap
        scenes.append({"id": scene["id"], "start": round(start, 3), "end": round(t, 3), "lines": lines})
    (HERE / "public").mkdir(exist_ok=True)
    voice = np.concatenate(audio)
    voice *= 0.97 / (np.max(np.abs(voice)) + 1e-9)  # loud enough for phone speakers
    sf.write(HERE / "public" / "voice.wav", voice, RATE)
    (HERE / "src").mkdir(exist_ok=True)
    (HERE / "src" / "timeline.json").write_text(
        json.dumps({"duration": round(t, 3), "scenes": scenes}, indent=1), encoding="utf-8"
    )
    print(f"total {t:.2f}s")


if __name__ == "__main__":
    main()
