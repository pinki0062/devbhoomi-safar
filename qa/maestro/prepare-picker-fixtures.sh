#!/usr/bin/env bash
# Make only synthetic files locally. Nothing uploaded. Push manually to disposable device.
set -euo pipefail
if [[ $# != 1 ]]; then echo "usage: bash prepare-picker-fixtures.sh OUTPUT_DIRECTORY" >&2; exit 2; fi
out="$1"
mkdir -p "$out"
ffmpeg -hide_banner -loglevel error -n -f lavfi -i "color=c=0x173B8F:s=810x450" -frames:v 1 -threads 1 "$out/qa-dsafar-poster.png"
ffmpeg -hide_banner -loglevel error -n -f lavfi -i "color=c=0xFFB870:s=810x450:r=25" -f lavfi -i "sine=frequency=440:sample_rate=44100" -t 5 -c:v libx264 -pix_fmt yuv420p -c:a aac -af volume=0.12 -movflags +faststart "$out/qa-dsafar-video.mp4"
echo "Synthetic PNG and 5-second MP4 with test tone created; inspect locally before adb push."
