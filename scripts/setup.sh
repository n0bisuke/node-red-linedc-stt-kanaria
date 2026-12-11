#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
echo "== ffmpeg =="
command -v ffmpeg >/dev/null || (sudo apt-get update && sudo apt-get install -y ffmpeg)
echo "== Python deps =="
pip install kaldi-native-fbank onnxruntime soundfile scipy numpy
echo "== Kanaria model =="
mkdir -p models/kanaria
base="https://huggingface.co/Parakeet-Inc/kanaria/resolve/main/onnx/v1_0"
for f in encoder.q8.onnx decoder.onnx joiner.onnx tokens.txt model.json; do
  [ -f "models/kanaria/$f" ] || curl -L -o "models/kanaria/$f" "$base/$f"
done
[ -f scripts/recognize.py ] || curl -L -o scripts/recognize.py "https://huggingface.co/Parakeet-Inc/kanaria/resolve/main/examples/v1_0/python/recognize.py"
if [ "${LLM:-0}" = "1" ]; then
  echo "== TinySwallow =="
  pip install llama-cpp-python --extra-index-url https://abetlen.github.io/llama-cpp-python/whl/cpu
  [ -f models/llm.gguf ] || curl -L -o models/llm.gguf "https://huggingface.co/SakanaAI/TinySwallow-1.5B-Instruct-GGUF/resolve/main/tinyswallow-1.5b-instruct-q5_k_m.gguf"
fi
echo "== done =="
