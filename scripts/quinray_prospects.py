r"""Quinray shared prospect list: the two calls a research agent may make, without ever showing the share code.

The code is read from the local job file (gitignored) or QUINRAY_SHARE_CODE; it is never printed, and any
code-like text in an answer is masked. Usage (from any agent, no heredoc / execute_code needed):

  python F:\AI-local-workspace\scripts\quinray_prospects.py info
  python F:\AI-local-workspace\scripts\quinray_prospects.py check a.com b.com      # or: check --file domains.txt
  python F:\AI-local-workspace\scripts\quinray_prospects.py add batch.json         # {"companies":[...]} or [...]

check prints KNOWN / NEW lists (200 domains per call). add validates each row (company + website required,
country = 2 letters, email only with its source page) and prints the API answer (added / skipped).
Guide rules (2026-12-19): only addresses a business publishes itself, `source` = that page; never guessed;
401 = key unknown or cut off, 403 = not allowed, 429 = over 600 calls an hour -> stop and report.
"""
import argparse
import glob
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

BASE = "https://quinray.com/v1/share"
JOB_GLOB = r"F:\AI-local-workspace\runtime\jobs\quinray-*.local.md"  # gitignored; the newest code wins
CODE_RE = re.compile(r"qsc_[A-Za-z0-9_\-]+")


def mask(text):
    return CODE_RE.sub("qsc_***", text or "")


def share_code():
    code = os.environ.get("QUINRAY_SHARE_CODE", "").strip()
    for path in sorted(glob.glob(JOB_GLOB), key=os.path.getmtime, reverse=True):
        if code:
            break
        found = re.findall(r"code=(qsc_[A-Za-z0-9_\-]+)", open(path, encoding="utf-8-sig").read())
        code = found[-1] if found else ""
    if not code:
        sys.exit("NO_CODE: no share code in QUINRAY_SHARE_CODE or the local job file; ask the owner for a link")
    return code


def call(method, path, params, body=None):
    query = urllib.parse.urlencode({"code": share_code(), **params})
    data = json.dumps(body).encode("utf-8") if body is not None else None
    req = urllib.request.Request(f"{BASE}/{path}?{query}", data=data, method=method,
                                 headers={"Content-Type": "application/json", "User-Agent": "quinray-prospects/1.0"})
    try:
        with urllib.request.urlopen(req, timeout=60) as resp:
            return resp.status, json.loads(resp.read().decode("utf-8", "replace"))
    except urllib.error.HTTPError as e:
        text = mask(e.read().decode("utf-8", "replace"))[:600]
        hint = {401: "key unknown, replaced or cut off: STOP and report",
                403: "not allowed: STOP and report", 429: "over 600 calls an hour: STOP, try later"}.get(e.code, "")
        sys.exit(f"HTTP {e.code} {hint}\n{text}")
    except urllib.error.URLError as e:
        sys.exit(f"NETWORK_ERROR {mask(str(e.reason))}")


def domain_of(value):
    value = value.strip().lower()
    host = urllib.parse.urlparse(value if "://" in value else "https://" + value).hostname or ""
    return host[4:] if host.startswith("www.") else host


def cmd_info(_):
    status, answer = call("GET", "info", {})
    print("STATUS", status)
    print(mask(json.dumps(answer, ensure_ascii=False))[:1500])


def cmd_check(args):
    items = list(args.domains)
    if args.file:
        items += [l.strip() for l in open(args.file, encoding="utf-8-sig") if l.strip() and not l.startswith("#")]
    domains = sorted({d for d in (domain_of(x) for x in items) if d})
    known = set()
    for i in range(0, len(domains), 200):
        _, answer = call("GET", "prospects", {"domains": ",".join(domains[i:i + 200])})
        data = answer.get("data", answer)
        known |= {d.lower() for d in data.get("known", [])}
    print(f"CHECKED {len(domains)}")
    print("KNOWN:", " ".join(sorted(known & set(domains))) or "-")
    print("NEW:", " ".join(d for d in domains if d not in known) or "-")


def cmd_add(args):
    raw = json.load(open(args.batch, encoding="utf-8-sig"))
    rows = raw.get("companies", []) if isinstance(raw, dict) else raw
    good, problems = [], []
    for n, row in enumerate(rows, 1):
        row = {k: (v.strip() if isinstance(v, str) else v) for k, v in row.items() if v not in (None, "", [])}
        why = []
        if not row.get("company") or not row.get("website"):
            why.append("company and website are required")
        if row.get("country") and not re.fullmatch(r"[A-Z]{2}", row["country"]):
            why.append("country must be 2 capital letters")
        if row.get("email") and not str(row.get("source", "")).startswith("http"):
            why.append("email needs its source page URL")
        if why:
            problems.append(f"row {n} ({row.get('company', '?')}): " + "; ".join(why))
        else:
            row.setdefault("domain", domain_of(row["website"]))
            good.append(row)
    for p in problems:
        print("REJECTED", p)
    if not good:
        sys.exit("NOTHING_TO_ADD")
    status, answer = call("POST", "prospects", {}, {"companies": good})
    print("STATUS", status, "SENT", len(good))
    print(mask(json.dumps(answer, ensure_ascii=False))[:3000])


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)
    sub.add_parser("info").set_defaults(fn=cmd_info)
    c = sub.add_parser("check")
    c.add_argument("domains", nargs="*")
    c.add_argument("--file")
    c.set_defaults(fn=cmd_check)
    a = sub.add_parser("add")
    a.add_argument("batch")
    a.set_defaults(fn=cmd_add)
    args = ap.parse_args()
    args.fn(args)


if __name__ == "__main__":
    main()
