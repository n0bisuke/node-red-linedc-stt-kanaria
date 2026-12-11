#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== ffmpeg =="
command -v ffmpeg >/dev/null || (sudo apt-get update && sudo apt-get install -y ffmpeg)

echo "== Python deps =="
pip install kaldi-native-fbank onnxruntime soundfile scipy numpy
pip install llama-cpp-python --extra-index-url https://abetlen.github.io/llama-cpp-python/whl/cpu

echo "== models =="
bash scripts/download_models.sh

echo "== done =="
