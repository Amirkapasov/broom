#!/bin/bash
# Rebuilds docs/demo.gif (English) and a vertical 1080x1920 promo video (Russian captions).
# The GIF has a moving camera, so every frame changes: 10 fps / 720 px / 96 colours keeps it near 4 MB.
# Uses a fake home folder: your real Desktop and Downloads are never touched.
# Usage: ./scripts/demo/make-demo.sh [vertical-output.mp4]
set -euo pipefail
cd "$(dirname "$0")/../.."

WORK="$(mktemp -d)"
VERTICAL_OUT="${1:-build/broom-vertical.mp4}"
mkdir -p build docs

# The demo renderer reuses the app's code (everything except the app's entry point).
swiftc -O -o "$WORK/demo" scripts/demo/*.swift $(ls Sources/Broom/*.swift | grep -v '/main.swift$')

# Blue accent = default macOS look, regardless of this Mac's accent color setting.
"$WORK/demo" gif "$WORK/en" -AppleLanguages '(en)' -AppleLocale en_US -AppleAccentColor 4
ffmpeg -loglevel error -y -framerate 30 -i "$WORK/en/frames/%04d.png" \
  -vf "fps=10,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96[p];[b][p]paletteuse=dither=bayer:bayer_scale=4" \
  docs/demo.gif

"$WORK/demo" vertical "$WORK/ru" -AppleLanguages '(ru)' -AppleLocale ru_RU -AppleAccentColor 4
# Synthesized sound effects (clicks, whooshes, hits) timed by the renderer, plus a little film grain.
scripts/demo/sfx.sh "$WORK/ru/sfx.txt" "$WORK/ru/sfx.wav"
ffmpeg -loglevel error -y -framerate 30 -i "$WORK/ru/frames/%04d.png" -i "$WORK/ru/sfx.wav" \
  -vf "scale=1080:1920:flags=lanczos,noise=alls=5:allf=t+u,format=yuv420p" \
  -c:v libx264 -preset slow -crf 20 -maxrate 14M -bufsize 28M -c:a aac -b:a 192k -shortest -movflags +faststart \
  "$VERTICAL_OUT"

rm -rf "$WORK"
echo "Wrote docs/demo.gif and $VERTICAL_OUT"
