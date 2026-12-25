"""Health report for the local Hermes team (stdlib only, read-only).

    python scripts\\team_health.py [--hours 24]

Shows: llama-server / gateway state, every agent session in the window (time, model calls,
tool calls, how much of the output was hidden reasoning), grouped Hermes errors/warnings, and
llama-server throughput from its newest log. Use it to spot duplicated work, slow turns and
recurring errors (see docs\\operations.md).
"""
import argparse
import datetime as dt
import glob
import json
import os
import re
import sqlite3
import sys
import urllib.request
from collections import Counter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HERMES = os.path.join(ROOT, "runtime", "hermes")
PROFILES = {"lead": HERMES, "coder": os.path.join(HERMES, "profiles", "coder"),
            "researcher": os.path.join(HERMES, "profiles", "researcher"),
            "operator": os.path.join(HERMES, "profiles", "operator"),
            "content": os.path.join(HERMES, "profiles", "content"),
            "sales": os.path.join(HERMES, "profiles", "sales")}


def section(title):
    print(f"\n=== {title} " + "=" * max(0, 70 - len(title)))


def llama_state():
    try:
        with urllib.request.urlopen("http://127.0.0.1:8090/health", timeout=3) as r:
            if json.load(r).get("status") != "ok":
                return "NOT llama-server (another program answers on port 8090)"
            return f"running (HTTP {r.status})"
    except Exception as exc:  # not running or busy
        return f"NOT reachable ({exc.__class__.__name__})"


def gateway_state():
    pid_file = os.path.join(HERMES, "gateway.pid")
    log = os.path.join(HERMES, "logs", "gateway.log")
    lines = open(log, encoding="utf-8", errors="replace").read().splitlines() if os.path.exists(log) else []
    start = max((i for i, l in enumerate(lines) if "Connecting to mattermost" in l), default=None)
    bots = []
    if start is not None:
        for l in lines[start:]:
            m = re.search(r"mattermost connected(?: \(profile: (\w+)\))?", l)
            if m:
                bots.append(m.group(1) or "lead")
    return ("pid file present" if os.path.exists(pid_file) else "no pid file"), sorted(set(bots))


def sessions(since):
    rows = []
    for name, home in PROFILES.items():
        db_path = os.path.join(home, "state.db")
        if not os.path.exists(db_path):
            continue
        db = sqlite3.connect(f"file:{db_path}?mode=ro", uri=True)
        for r in db.execute(
                """select id, source, coalesce(title,''), started_at, coalesce(ended_at, last_activity_at, started_at),
                          api_call_count, tool_call_count, coalesce(output_tokens,0), parent_session_id is not null
                   from sessions where started_at >= ? order by started_at""", (since.timestamp(),)):
            reas, content, last = db.execute(
                """select coalesce(sum(case when role='assistant' then length(coalesce(reasoning_content, reasoning, '')) end),0),
                          coalesce(sum(case when role='assistant' then length(coalesce(content,'')) + length(coalesce(tool_calls,'')) end),0),
                          max(timestamp)
                   from messages where session_id=?""", (r[0],)).fetchone()
            if last:  # real end = last message (one-shot sessions never get ended_at)
                r = r[:4] + (last,) + r[5:]
            rows.append((name, r, reas, content))
        db.close()
    return sorted(rows, key=lambda x: x[1][3])


def grouped_log(path, since, levels=("ERROR", "WARNING")):
    c = Counter()
    if not os.path.exists(path):
        return c
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.match(r"(\d{4}-\d\d-\d\d \d\d:\d\d:\d\d)", line)
        if not m or dt.datetime.strptime(m.group(1), "%Y-%m-%d %H:%M:%S") < since:
            continue
        if not any(f" {lv} " in line for lv in levels):
            continue
        msg = re.sub(r"^\S+ \S+ ", "", line.strip())
        msg = re.sub(r"\[[^\]]{20,}\] ", "", msg)          # session tags
        msg = re.sub(r"\d+(\.\d+)?", "N", msg)[:150]
        c[msg] += 1
    return c


def llama_stats():
    logs = sorted(glob.glob(os.path.join(ROOT, "logs", "llama-server-*.log")), key=os.path.getmtime)
    if not logs:
        return None
    text = open(logs[-1], encoding="utf-8", errors="replace").read()
    pe = [(float(a), int(b)) for a, b in re.findall(r"prompt eval time =\s+([\d.]+) ms /\s+(\d+) tokens", text)]
    ge = [(float(a), int(b)) for a, b in re.findall(r"\|\s+eval time =\s+([\d.]+) ms /\s+(\d+) tokens", text)]
    return os.path.basename(logs[-1]), pe, ge


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--hours", type=float, default=24)
    args = ap.parse_args()
    sys.stdout.reconfigure(encoding="utf-8")
    since = dt.datetime.now() - dt.timedelta(hours=args.hours)

    section("State")
    pid, bots = gateway_state()
    print(f"llama-server : {llama_state()}")
    print(f"gateway      : {pid}; Mattermost bots connected since last start: {', '.join(bots) or 'none'}")

    section(f"Agent sessions (last {args.hours:g} h)")
    rows = sessions(since)
    total_min = 0
    for name, r, reas, content in rows:
        start = dt.datetime.fromtimestamp(r[3])
        minutes = (r[4] - r[3]) / 60
        total_min += minutes
        share = f"{100 * reas / (reas + content):.0f}%" if reas + content else "-"
        kind = "sub" if r[8] else r[1]
        print(f"{start:%m-%d %H:%M} {name:<10} {kind:<10} {minutes:5.1f} min  calls={r[5] or 0:<3} tools={r[6] or 0:<3} "
              f"out={r[7]:<6} reasoning={share:<4} {r[2][:45]}")
    print(f"-- {len(rows)} sessions, {total_min:.0f} agent-minutes (overlapping sessions share one GPU)")
    starts = Counter((r[1][3] // 120, r[1][1]) for r in rows if r[1][1] == "mattermost")
    dup = sum(1 for k, v in starts.items() if v > 1)
    if dup:
        print(f"!! {dup} time(s) two agents started on Mattermost within the same 2 minutes: possible duplicated work")

    section("Hermes errors / warnings (grouped, all profiles)")
    c = Counter()
    for name, home in PROFILES.items():
        for msg, n in grouped_log(os.path.join(home, "logs", "errors.log"), since).items():
            c[f"[{name}] {msg}"] += n
    for msg, n in c.most_common(15):
        print(f"{n:>4}  {msg}")
    if not c:
        print("none")

    section("Bot loop guard (messages from another bot that started no turn)")
    g = Counter()
    for name, home in PROFILES.items():
        path = os.path.join(home, "logs", "agent.log")
        for msg, n in grouped_log(path, since, levels=("INFO",)).items():
            m = re.search(r"Bot loop guard ended a bot exchange .*\((\w+) from", msg)
            if m:
                g[f"{name} dropped a bot message: {m.group(1)}"] += n
    for msg, n in g.most_common():
        print(f"{n:>4}  {msg}")
    print("none" if not g else "-- reply_to_reply / max_hops on a real hand-off = work silently lost; "
                               "see docs\\operations.md")

    section("llama-server (newest log)")
    st = llama_stats()
    if not st:
        print("no log in logs\\")
    else:
        name, pe, ge = st
        ptok, pms = sum(t for _, t in pe), sum(m for m, _ in pe)
        gtok, gms = sum(t for _, t in ge), sum(m for m, _ in ge)
        print(f"log {name}: {len(pe)} requests")
        if pms:
            print(f"prompt read : {ptok} tokens in {pms / 1000:.0f} s ({ptok / (pms / 1000):.0f} tok/s); "
                  f"{sum(1 for _, t in pe if t > 15000)} re-reads > 15K tokens (cache misses)")
        if gms:
            print(f"generation  : {gtok} tokens in {gms / 1000:.0f} s ({gtok / (gms / 1000):.1f} tok/s)")


if __name__ == "__main__":
    main()
