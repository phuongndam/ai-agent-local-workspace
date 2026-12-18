r"""Real-task speed of llama-server from its log files (print_timing lines). Standard library only.
Usage: python -I scripts\llama_speed.py logs\llama-server-<date>-<time>.log [more logs ...]
Prompt speed counts prompts with >= 2000 new tokens; generation speed counts answers with >= 200 tokens.
Used for the IQ3_XXS / Q3_K_XXS comparison in docs\llama-tuning.md.
"""
import re
import statistics
import sys

sys.stdout.reconfigure(encoding="utf-8")

prompt, gen = [], []
pending = None
for path in sys.argv[1:]:
    for line in open(path, encoding="utf-8", errors="replace"):
        line = re.sub(r"\x1b\[[0-9;]*m", "", line)
        m = re.search(r"prompt eval time =\s*([\d.]+) ms /\s*(\d+) tokens .*?([\d.]+) tokens per second", line)
        if m:
            pending = (int(m.group(2)), float(m.group(3)))
            continue
        m = re.search(r"\s eval time =\s*([\d.]+) ms /\s*(\d+) tokens .*?([\d.]+) tokens per second", line)
        if m and pending:
            ptok, pps = pending
            if ptok >= 2000:
                prompt.append(pps)
            if int(m.group(2)) >= 200:
                gen.append(float(m.group(3)))
            pending = None


def show(name, xs):
    if xs:
        print(f"{name}: n={len(xs)} median={statistics.median(xs):.1f} min={min(xs):.1f} max={max(xs):.1f}")
    else:
        print(f"{name}: no samples")


show("prompt tok/s (prompts >= 2000 new tokens)", prompt)
show("gen tok/s (outputs >= 200 tokens)", gen)
