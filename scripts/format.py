import os
import sys
from llama_cpp import Llama

raw = sys.stdin.read().strip()
system = os.environ.get("PROMPT", "")
if not system:
    print(raw)
    sys.exit(0)
llm = Llama(model_path="models/llm.gguf", n_ctx=4096, n_threads=4, verbose=False)
out = llm.create_chat_completion(
    messages=[
        {"role": "system", "content": system},
        {"role": "user", "content": raw},
    ],
    temperature=0.3,
    max_tokens=800,
)
print(out["choices"][0]["message"]["content"].strip())
