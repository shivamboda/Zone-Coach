#!/usr/bin/env bash
# Copies app screenshots, fonts and icons into public/, then renders the voice
# and sound effects. Run from tools/tutorial_video after regenerating the
# screenshots (see README.md).
set -euo pipefail
cd "$(dirname "$0")"
G=../../test/screenshots/goldens
mkdir -p public/screens public/fonts
cp $G/10_live_run.png public/screens/live_above.png
cp $G/10_live_run_in_zone.png public/screens/live_in.png
for n in 01_home 04_prerun 08_summary 08_summary_scrolled 05_recovery 03_route_detail; do
  cp $G/dark_$n.png public/screens/$n.png
done
F="${FLUTTER_ROOT:-C:/src/flutter}/bin/cache/artifacts/material_fonts"
cp "$F"/roboto-{black,bold,medium,regular}.ttf public/fonts/
PY=../voice_pack/.venv/Scripts/python.exe
$PY gen_voice.py
$PY gen_sfx.py
