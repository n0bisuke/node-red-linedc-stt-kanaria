"""Transcribe one utterance with Kanaria's ONNX models on the CPU."""

import argparse
from math import gcd
from pathlib import Path

import kaldi_native_fbank as knf
import numpy as np
import onnxruntime as ort
import soundfile as sf
from scipy.signal import resample_poly


def audio_features(path: Path) -> np.ndarray:
    audio, rate = sf.read(path, dtype="float32", always_2d=True)
    samples = audio.mean(axis=1)
    if rate != 16000 and samples.size:
        divisor = gcd(rate, 16000)
        samples = resample_poly(samples, 16000 // divisor, rate // divisor)
    if not 9 <= (len(samples) + 80) // 160 <= 6000:
        raise ValueError("Use one utterance of about 0.09 to 60 seconds.")

    options = knf.FbankOptions()
    options.frame_opts.samp_freq = 16000
    options.frame_opts.frame_length_ms = 25
    options.frame_opts.frame_shift_ms = 10
    options.frame_opts.dither = 0
    options.frame_opts.snip_edges = False
    options.frame_opts.window_type = "povey"
    options.frame_opts.preemph_coeff = 0.97
    options.mel_opts.num_bins = 80
    options.mel_opts.low_freq = 20
    options.mel_opts.high_freq = 7600

    fbank = knf.OnlineFbank(options)
    fbank.accept_waveform(16000, samples.tolist())
    fbank.input_finished()
    return np.asarray([fbank.get_frame(i) for i in range(fbank.num_frames_ready)], dtype=np.float32)


def session(path: Path, threads: int) -> ort.InferenceSession:
    options = ort.SessionOptions()
    options.intra_op_num_threads = threads
    return ort.InferenceSession(str(path), options, providers=["CPUExecutionProvider"])


def recognize(audio: Path, model_dir: Path, precision: str) -> str:
    features = audio_features(audio)
    encoder_file = "encoder.q8.onnx" if precision == "q8" else "encoder.onnx"
    encoder = session(model_dir / encoder_file, threads=4)
    decoder = session(model_dir / "decoder.onnx", threads=1)
    joiner = session(model_dir / "joiner.onnx", threads=1)

    lines = (model_dir / "tokens.txt").read_text(encoding="utf-8").splitlines()
    pairs = (line.rsplit(" ", 1) for line in lines)
    tokens = {int(index): token for token, index in pairs}
    frames, lengths = encoder.run(
        ["encoder_out", "encoder_out_lens"],
        {"x": features[None], "x_lens": np.array([len(features)], dtype=np.int64)},
    )

    # Kanaria uses a two-token context. -1 represents zero padding and 0 is blank.
    context = np.array([[-1, 0]], dtype=np.int64)
    decoder_out = decoder.run(["decoder_out"], {"y": context})[0]
    transcript = []
    for index in range(int(lengths[0])):
        logits = joiner.run(
            ["logit"], {"encoder_out": frames[0, index : index + 1], "decoder_out": decoder_out}
        )[0]
        token = int(logits.argmax())
        if token != 0:
            transcript.append(tokens[token])
            context[0] = [context[0, 1], token]
            decoder_out = decoder.run(["decoder_out"], {"y": context})[0]
    return "".join(transcript).replace("▁", " ").strip()


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("audio", type=Path, help="Input audio file")
    parser.add_argument("--model-dir", type=Path, default=Path("onnx/v1_0"))
    parser.add_argument("--encoder", choices=("fp32", "q8"), default="q8")
    args = parser.parse_args()
    print(recognize(args.audio, args.model_dir, args.encoder))


if __name__ == "__main__":
    main()
