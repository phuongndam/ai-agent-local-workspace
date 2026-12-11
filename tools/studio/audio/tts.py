"""Text -> voiceover WAV with Kokoro-82M (kokoro-onnx, runs on CPU, Apache-2.0 weights).

  python tts.py --text "Hello world" --out vo.wav [--voice af_heart] [--speed 1.0] [--lang en-us]
  python tts.py --file script.txt --out vo.wav

Run it with the studio venv: F:\\AI-local-workspace\\tools\\studio\\audio\\.venv\\Scripts\\python.exe
Good English voices: af_heart, af_bella (US female), am_michael, am_fenrir (US male), bf_emma (UK female), bm_george (UK male).
Prints the duration, so the video length can follow the voice.
"""
import argparse
import pathlib
import sys

import numpy as np
import soundfile as sf
from kokoro_onnx import Kokoro

MODELS = pathlib.Path(__file__).resolve().parent / "models"


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--text")
    ap.add_argument("--file")
    ap.add_argument("--out", required=True)
    ap.add_argument("--voice", default="af_heart")
    ap.add_argument("--speed", type=float, default=1.0)
    ap.add_argument("--lang", default="en-us")
    ap.add_argument("--pause", type=float, default=0.35, help="seconds of silence between paragraphs")
    a = ap.parse_args()
    text = a.text if a.text else pathlib.Path(a.file).read_text(encoding="utf-8") if a.file else None
    if not text or not text.strip():
        sys.exit("ERROR: give --text or --file")

    k = Kokoro(str(MODELS / "kokoro-v1.0.onnx"), str(MODELS / "voices-v1.0.bin"))
    parts, sr = [], 24000
    for para in [p.strip() for p in text.replace("\r", "").split("\n") if p.strip()]:
        samples, sr = k.create(para, voice=a.voice, speed=a.speed, lang=a.lang)
        parts += [samples, np.zeros(int(sr * a.pause), dtype=np.float32)]
    audio = np.concatenate(parts[:-1]) if parts else np.zeros(1, dtype=np.float32)
    out = pathlib.Path(a.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    sf.write(str(out), audio, sr)
    print(f"OK: {out} ({len(audio) / sr:.2f}s, voice {a.voice})")


if __name__ == "__main__":
    main()
