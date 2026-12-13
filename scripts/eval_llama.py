"""Quality spot-check of a running llama-server on tasks like the team's. Standard library only.
Usage: python -I scripts\\eval_llama.py --url http://127.0.0.1:8080 --out eval.json [--image some.jpg]
Nine tasks (math, dates, tool call, caption rules, JSON from Vietnamese, code with tests, Vietnamese,
vision, a fact hidden in ~16K tokens), each graded automatically; answers are saved for side-by-side reading.
Greedy decoding, reasoning_effort=low. Used to compare quants in docs\\llama-tuning.md.
"""
import argparse, base64, json, os, re, subprocess, sys, tempfile, time, urllib.request, random

sys.stdout.reconfigure(encoding="utf-8")


def chat(url, messages, max_tokens=3000, tools=None, effort="low"):
    body = {"model": "qwen4-35b-a3b", "messages": messages, "max_tokens": max_tokens,
            "temperature": 0, "seed": 1, "reasoning_effort": effort, "cache_prompt": False}
    if tools:
        body["tools"] = tools
    req = urllib.request.Request(url + "/v1/chat/completions", data=json.dumps(body).encode("utf-8"),
                                 headers={"Content-Type": "application/json; charset=utf-8"})
    t0 = time.time()
    with urllib.request.urlopen(req, timeout=1800) as r:
        out = json.load(r)
    out["_secs"] = round(time.time() - t0, 1)
    return out


def text_of(resp):
    return (resp["choices"][0]["message"].get("content") or "").strip()


def last_line(s):
    lines = [l for l in s.strip().splitlines() if l.strip()]
    return lines[-1] if lines else ""


def t_math(url, a):
    q = ("A cafe sells iced lattes for $4.50 and cookies for $2.25. On Monday it sold 38 lattes, and the number of "
         "cookies was 3 times the number of lattes minus 10. What was the total revenue in dollars? "
         "Put only the number on the last line.")
    r = chat(url, [{"role": "user", "content": q}])
    ans = text_of(r)
    return r, ans, bool(re.search(r"\b405(\.0+)?\b", last_line(ans)))


def t_days(url, a):
    q = "Today is Sunday. What day of the week will it be 100 days from today? Answer with one word."
    r = chat(url, [{"role": "user", "content": q}])
    ans = text_of(r)
    return r, ans, "tuesday" in ans.lower() and "monday" not in ans.lower()


def t_tool(url, a):
    tools = [{"type": "function", "function": {
        "name": "schedule_post", "description": "Schedule a social post",
        "parameters": {"type": "object", "properties": {
            "date": {"type": "string", "description": "YYYY-MM-DD"},
            "time": {"type": "string", "description": "HH:MM, Vietnam time"},
            "channels": {"type": "array", "items": {"type": "string", "enum": ["facebook", "instagram"]}},
            "caption": {"type": "string"}},
            "required": ["date", "time", "channels", "caption"]}}}]
    q = ("Lên lịch bài 'Cold brew at home' lúc 18:30 ngày 2026-12-22 lên Facebook và Instagram, "
         "caption tiếng Anh ngắn kèm đúng 3 hashtag.")
    r = chat(url, [{"role": "user", "content": q}], tools=tools)
    msg = r["choices"][0]["message"]
    calls = msg.get("tool_calls") or []
    ok = False
    shown = json.dumps(calls, ensure_ascii=False) if calls else (msg.get("content") or "")
    if calls and calls[0]["function"]["name"] == "schedule_post":
        try:
            args = json.loads(calls[0]["function"]["arguments"])
            ok = (args.get("date") == "2026-12-22" and args.get("time") == "18:30"
                  and sorted(args.get("channels", [])) == ["facebook", "instagram"]
                  and len(re.findall(r"#\w+", args.get("caption", ""))) == 3)
        except (ValueError, KeyError, TypeError):
            ok = False
    return r, shown, ok


def t_caption(url, a):
    q = ("Write an Instagram caption in English for a reel about a layered iced latte. Requirements: under 40 words "
         "(not counting hashtags), include the exact phrase 'iced latte recipe', end the text with a question, then "
         "exactly 4 hashtags on the last line. Output only the caption.")
    r = chat(url, [{"role": "user", "content": q}])
    ans = text_of(r)
    lines = [l for l in ans.splitlines() if l.strip()]
    tags = re.findall(r"#\w+", lines[-1]) if lines else []
    body = " ".join(lines[:-1])
    ok = (len(tags) == 4 and "iced latte recipe" in ans.lower() and body.rstrip().endswith("?")
          and len(body.split()) < 40 and "#" not in body)
    return r, ans, ok


def t_json(url, a):
    q = ("Chỉ trả về JSON, không giải thích, với các khóa \"ngay\" (YYYY-MM-DD), \"gio\" (HH:MM, 24 giờ) và "
         "\"chu_de\" cho câu sau: Đăng bài về matcha vào 7 giờ tối ngày 23 tháng 12 năm 2026.")
    r = chat(url, [{"role": "user", "content": q}])
    ans = text_of(r)
    m = re.search(r"\{.*\}", ans, re.S)
    ok = False
    if m:
        try:
            d = json.loads(m.group(0))
            ok = d.get("ngay") == "2026-12-23" and d.get("gio") == "19:00" and "matcha" in str(d.get("chu_de", "")).lower()
        except ValueError:
            pass
    return r, ans, ok


def t_code(url, a):
    q = ("Write a Python function slug(s: str) -> str that lowercases the text, converts Vietnamese letters with "
         "diacritics to plain ASCII (including đ -> d), replaces every run of characters that are not a-z or 0-9 with "
         "a single '-', and strips leading and trailing '-'. Use only the standard library. "
         "Output only one python code block.")
    r = chat(url, [{"role": "user", "content": q}])
    ans = text_of(r)
    m = re.search(r"```(?:python)?\n(.*?)```", ans, re.S)
    code = m.group(1) if m else ans
    test = code + "\n\nassert slug('Cà phê sữa đá — Hà Nội!') == 'ca-phe-sua-da-ha-noi', slug('Cà phê sữa đá — Hà Nội!')\n" \
                  "assert slug('  Hello, World  ') == 'hello-world'\nassert slug('Đường ĐI') == 'duong-di'\nprint('OK')\n"
    with tempfile.TemporaryDirectory() as d:
        p = os.path.join(d, "t.py")
        with open(p, "w", encoding="utf-8") as f:
            f.write(test)
        try:
            # -X utf8: answers often print Vietnamese, and a Windows console defaults to cp1252
            res = subprocess.run([sys.executable, "-I", "-X", "utf8", p], capture_output=True, text=True,
                                 encoding="utf-8", errors="replace", timeout=20, cwd=d)
            ok = res.returncode == 0 and "OK" in res.stdout
            note = (res.stdout + res.stderr)[-300:]
        except subprocess.TimeoutExpired:
            ok, note = False, "timeout"
    return r, ans + "\n--- test: " + note, ok


def t_viet(url, a):
    q = "Giải thích ngắn gọn trong đúng 3 câu, bằng tiếng Việt, vì sao đăng bài đều đặn mỗi ngày giúp tăng lượt xem trên Instagram."
    r = chat(url, [{"role": "user", "content": q}])
    ans = text_of(r)
    sentences = [s for s in re.split(r"(?<=[.!?])\s+", ans.strip()) if s.strip()]
    viet = len(re.findall(r"[ăâđêôơưàảãáạằẳẵắặầẩẫấậèẻẽéẹềểễếệìỉĩíịòỏõóọồổỗốộờởỡớợùủũúụừửữứựỳỷỹýỵ]", ans.lower())) > 20
    return r, ans, viet and 2 <= len(sentences) <= 4


def t_vision(url, a):
    if not a.image or not os.path.exists(a.image):
        return None, "no image", False
    b64 = base64.b64encode(open(a.image, "rb").read()).decode()
    msg = [{"role": "user", "content": [
        {"type": "image_url", "image_url": {"url": "data:image/jpeg;base64," + b64}},
        {"type": "text", "text": "What drink is shown or being prepared in this picture? Answer in one short English sentence."}]}]
    r = chat(url, msg, max_tokens=1500)
    ans = text_of(r)
    return r, ans, bool(re.search(r"latte|coffee|espresso", ans, re.I))


def t_needle(url, a):
    rnd = random.Random(7)
    words = ["alpha", "river", "matrix", "garden", "signal", "orbit", "copper", "lantern", "harbor", "falcon"]
    filler = [" ".join(rnd.choice(words) + str(rnd.randint(0, 999)) for _ in range(40)) + "." for _ in range(300)]
    filler.insert(190, "Note for the team: the backup code for the Suonghach account is PLUM-4821.")
    q = "\n".join(filler) + "\n\nWhat is the backup code for the Suonghach account? Answer with the code only."
    r = chat(url, [{"role": "user", "content": q}], max_tokens=800)
    ans = text_of(r)
    return r, ans, "PLUM-4821" in ans


TASKS = [("math", t_math), ("days", t_days), ("tool_call", t_tool), ("caption_rules", t_caption),
         ("json_vi", t_json), ("code_slug", t_code), ("vietnamese", t_viet), ("vision", t_vision),
         ("needle_16k", t_needle)]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--url", default="http://127.0.0.1:8091")
    ap.add_argument("--out", required=True)
    ap.add_argument("--image")
    a = ap.parse_args()
    results = []
    for name, fn in TASKS:
        try:
            r, shown, ok = fn(a.url, a)
            t = (r or {}).get("timings", {})
            results.append({"task": name, "pass": bool(ok), "secs": (r or {}).get("_secs"),
                            "gen_tokens": t.get("predicted_n"), "prompt_tokens": t.get("prompt_n"),
                            "answer": shown})
        except Exception as e:  # keep going: one broken task must not hide the others
            results.append({"task": name, "pass": False, "error": repr(e)})
        x = results[-1]
        print("%-14s %-4s %6ss  gen %s" % (name, "PASS" if x["pass"] else "FAIL", x.get("secs"), x.get("gen_tokens")))
    with open(a.out, "w", encoding="utf-8") as f:
        json.dump(results, f, ensure_ascii=False, indent=1)
    print("passed %d/%d" % (sum(x["pass"] for x in results), len(results)))


if __name__ == "__main__":
    main()
