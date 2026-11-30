"""Render Zone Coach's voice clips with the Kokoro neural TTS model.

Runs on a developer PC (CPU is fine; ~15 min for the full pack). The app
ships only the resulting MP3 clips — never the model.

Setup (once):
    python -m venv tools/voice_pack/.venv
    tools/voice_pack/.venv/Scripts/pip install kokoro-onnx soundfile lameenc
    # Download into tools/voice_pack/models/ from
    # https://github.com/thewh1teagle/kokoro-onnx/releases/tag/model-files-v1.0
    #   kokoro-v1.0.onnx, voices-v1.0.bin

Usage:
    dart run tool/export_voice_phrases.dart
    tools/voice_pack/.venv/Scripts/python tools/voice_pack/generate.py --voice af_heart

Only clips whose text changed (or that are missing) are re-rendered, so
adding a phrase is quick.

Licences: Kokoro model weights are Apache-2.0, so generated audio can be
shipped in this MIT project. lameenc (LGPL) is only used here, on the
developer's machine, and is not distributed with the app.
"""

import argparse
import hashlib
import json
import sys
import time
from pathlib import Path

import lameenc
import numpy as np
from kokoro_onnx import Kokoro

HERE = Path(__file__).resolve().parent
ROOT = HERE.parent.parent

SAMPLE_RATE = 24000
# Short silence after each clip, so joined clips sound like natural pauses
# between sentences instead of being glued together.
TAIL_SILENCE_S = 0.18
LEAD_SILENCE_S = 0.03
SILENCE_THRESHOLD = 0.012


def trim(samples: np.ndarray) -> np.ndarray:
    """Remove the model's leading/trailing silence, then add our own."""
    loud = np.where(np.abs(samples) > SILENCE_THRESHOLD)[0]
    if len(loud):
        samples = samples[max(0, loud[0] - 240) : loud[-1] + 480]
    lead = np.zeros(int(SAMPLE_RATE * LEAD_SILENCE_S), dtype=np.float32)
    tail = np.zeros(int(SAMPLE_RATE * TAIL_SILENCE_S), dtype=np.float32)
    return np.concatenate([lead, samples.astype(np.float32), tail])


def to_mp3(samples: np.ndarray, rate: int) -> bytes:
    pcm = (np.clip(samples, -1, 1) * 32767).astype("<i2").tobytes()
    enc = lameenc.Encoder()
    enc.set_bit_rate(24)  # kbit/s — clear speech, small files
    enc.set_in_sample_rate(rate)
    enc.set_channels(1)
    enc.set_quality(2)  # 2 = high quality encoding
    return enc.encode(pcm) + enc.flush()


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--voice", default="af_heart")
    ap.add_argument("--speed", type=float, default=1.0)
    ap.add_argument("--limit", type=int, default=0, help="render only N clips (testing)")
    args = ap.parse_args()

    phrases = json.loads((HERE / "phrases.json").read_text(encoding="utf-8"))
    out_dir = ROOT / "assets" / "voice" / args.voice
    out_dir.mkdir(parents=True, exist_ok=True)
    index_path = out_dir / "index.json"
    # index.json records which text each clip was rendered from, so changed
    # phrases are re-rendered and unchanged ones skipped.
    index = json.loads(index_path.read_text()) if index_path.exists() else {}

    lang = "en-gb" if args.voice.startswith("b") else "en-us"
    kokoro = Kokoro(str(HERE / "models/kokoro-v1.0.onnx"), str(HERE / "models/voices-v1.0.bin"))

    todo = [
        (key, text)
        for key, text in phrases.items()
        if index.get(key) != hashlib.sha1(text.encode()).hexdigest()[:12]
        or not (out_dir / f"{key}.mp3").exists()
    ]
    if args.limit:
        todo = todo[: args.limit]
    print(f"{len(phrases)} phrases, {len(todo)} to render with {args.voice}", flush=True)

    start = time.time()
    for i, (key, text) in enumerate(todo, 1):
        samples, rate = kokoro.create(text, voice=args.voice, speed=args.speed, lang=lang)
        (out_dir / f"{key}.mp3").write_bytes(to_mp3(trim(samples), rate))
        index[key] = hashlib.sha1(text.encode()).hexdigest()[:12]
        if i % 50 == 0 or i == len(todo):
            index_path.write_text(json.dumps(index, indent=0, sort_keys=True))
            rate_s = (time.time() - start) / i
            print(f"  {i}/{len(todo)}  ~{rate_s * (len(todo) - i) / 60:.1f} min left", flush=True)

    # Remove clips no longer in the catalogue.
    for f in out_dir.glob("*.mp3"):
        if f.stem not in phrases:
            f.unlink()
            index.pop(f.stem, None)
    index_path.write_text(json.dumps(index, indent=0, sort_keys=True))
    size = sum(f.stat().st_size for f in out_dir.glob("*.mp3")) / 1e6
    print(f"Done: {len(phrases)} clips, {size:.1f} MB in {out_dir.relative_to(ROOT)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
