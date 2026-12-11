#!/usr/bin/env bash
set -e
IN="$1"
WAV="/tmp/$(basename "$IN" | sed 's/\.[^.]*$//').wav"
ffmpeg -y -v error -i "$IN" -ar 16000 -ac 1 "$WAV"
python scripts/recognize.py "$WAV" --model-dir models/kanaria 2>/dev/null
