"""Benchmark the RUNNING llama-server (start it with scripts\\start-llama.bat first).

Measures: generation speed (short prompt) and prompt-processing speed (long prompt, cache off).
Standard library only.  Usage:  python scripts\\bench_llama.py [--words 6000] [--url http://127.0.0.1:8080]
"""
import argparse
import json
import random
import subprocess
import sys
import time
import urllib.request

sys.stdout.reconfigure(encoding="utf-8")


def chat(url, messages, max_tokens, cache=True):
    body = {"model": "qwen4-35b-a3b", "messages": messages, "max_tokens": max_tokens,
            "reasoning_effort": "off", "cache_prompt": cache}
    req = urllib.request.Request(url + "/v1/chat/completions", data=json.dumps(body).encode("utf-8"),
                                 headers={"Content-Type": "application/json; charset=utf-8"})
    with urllib.request.urlopen(req, timeout=3600) as r:
        return json.load(r)


def gpu_info():
    try:
        out = subprocess.run(["nvidia-smi", "--query-gpu=name,memory.used,memory.total,pcie.link.gen.max,pcie.link.width.current",
                              "--format=csv,noheader"], capture_output=True, text=True, timeout=10).stdout.strip()
        return out or "n/a"
    except OSError:
        return "n/a"


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:8080")
    ap.add_argument("--words", type=int, default=6000, help="long-prompt size in words (~4 tokens each)")
    a = ap.parse_args()

    print("GPU:", gpu_info())
    msg = [{"role": "user", "content": "Viết một đoạn văn khoảng 250 từ bằng tiếng Việt giới thiệu về Hà Nội."}]
    chat(a.url, msg, 64)                                  # warm-up
    t = chat(a.url, msg, 400)["timings"]
    print("generation : %5.1f tok/s  (%d tokens)" % (t["predicted_per_second"], t["predicted_n"]))

    random.seed(time.time())
    words = ["alpha", "river", "matrix", "garden", "signal", "orbit", "copper", "lantern", "harbor", "falcon"]
    text = " ".join(random.choice(words) + str(random.randint(0, 999)) for _ in range(a.words))
    msg = [{"role": "user", "content": text + "\n\nHow many words above start with 'falcon'? Guess a number."}]
    t = chat(a.url, msg, 32, cache=False)["timings"]
    print("prompt     : %5.1f tok/s  (%d tokens in %.1f s)" % (t["prompt_per_second"], t["prompt_n"], t["prompt_ms"] / 1000))
    print("gen @ long : %5.1f tok/s" % t["predicted_per_second"])


if __name__ == "__main__":
    main()
