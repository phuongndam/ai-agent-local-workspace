r"""Post a reply as ai-lead into a thread of the team channel (~ai-team), from a text/markdown file.

Why: Hermes cron delivery to `mattermost:<channel>:<root>` fails with 403 (the Mattermost plugin has no target
parser, so "channel:root" is sent as the channel id). Relayed jobs run with --deliver local and post their
progress / final report with this script instead. The bot token stays in config\hermes\mattermost.local.env;
it is never printed. Share codes (qsc_...) in the text are masked.

  python F:\AI-local-workspace\scripts\mm_reply.py --root <post id of the thread> --file report.md
  python F:\AI-local-workspace\scripts\mm_reply.py [--root <post id>] --text "..." --attach a.pdf b.xlsx   # up to 10 files

Without --root the message starts a new thread. .md and .csv attachments are turned into PDF and Excel first
(scripts\doc_to_pdf.py), so people can open them on any computer.
"""
import argparse
import json
import os
import re
import sys
import urllib.error
import urllib.parse
import urllib.request

ENV_FILE = r"F:\AI-local-workspace\config\hermes\mattermost.local.env"
MAX_POST = 15000  # Mattermost limit is 16383 characters


def load_env():
    env = {}
    for line in open(ENV_FILE, encoding="utf-8-sig"):
        m = re.match(r"^\s*([A-Z_]+)\s*=\s*(.*)$", line)
        if m:
            env[m.group(1)] = m.group(2).strip().strip('"')
    return env


def api(env, method, path, body=None):
    req = urllib.request.Request(env["MATTERMOST_URL"].rstrip("/") + "/api/v4/" + path, method=method,
                                 data=json.dumps(body).encode("utf-8") if body is not None else None,
                                 headers={"Authorization": "Bearer " + env["LEAD_TOKEN"],
                                          "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req, timeout=30) as resp:
            return json.load(resp)
    except urllib.error.HTTPError as e:
        sys.exit(f"HTTP {e.code}: {e.read().decode('utf-8', 'replace')[:300]}")


def upload(env, channel, path):
    name = urllib.parse.quote(os.path.basename(path))
    req = urllib.request.Request(f"{env['MATTERMOST_URL'].rstrip('/')}/api/v4/files?channel_id={channel}&filename={name}", method="POST",
                                 data=open(path, "rb").read(), headers={"Authorization": "Bearer " + env["LEAD_TOKEN"],
                                                                        "Content-Type": "application/octet-stream"})
    try:
        with urllib.request.urlopen(req, timeout=300) as resp:
            return json.load(resp)["file_infos"][0]["id"]
    except urllib.error.HTTPError as e:
        sys.exit(f"HTTP {e.code} for {path}: {e.read().decode('utf-8', 'replace')[:300]}")


def chunks(text):
    while len(text) > MAX_POST:
        cut = text.rfind("\n", 0, MAX_POST)
        cut = cut if cut > MAX_POST // 2 else MAX_POST
        yield text[:cut]
        text = text[cut:].lstrip("\n")
    if text.strip():
        yield text


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--root", help="post id of the thread's first message; leave out to start a new thread")
    ap.add_argument("--file", help="UTF-8 text / markdown to post")
    ap.add_argument("--text", default="", help="short message, instead of --file")
    ap.add_argument("--attach", nargs="+", default=[], help="files to attach to the last message (at most 10)")
    args = ap.parse_args()
    env = load_env()
    channel, root_id = env["MATTERMOST_TEAM_CHANNEL"], ""
    if args.root:
        root = api(env, "GET", f"posts/{args.root}")
        if root.get("channel_id") != channel:
            sys.exit("REFUSED: that thread is not in the team channel")
        root_id = root.get("root_id") or root["id"]
    text = open(args.file, encoding="utf-8-sig").read() if args.file else args.text.replace("\\n", "\n")
    text = re.sub(r"qsc_[A-Za-z0-9_\-]+", "qsc_***", text).strip()
    if not text:
        sys.exit("EMPTY: nothing to post")
    if len(args.attach) > 10:
        sys.exit("TOO MANY: Mattermost takes 10 files per message")
    ids = []
    if args.attach:
        sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
        from doc_to_pdf import convert
        ids = [upload(env, channel, convert(p)) for p in args.attach]
    parts = list(chunks(text))
    for i, part in enumerate(parts):
        post = api(env, "POST", "posts", {"channel_id": channel, "root_id": root_id, "message": part,
                                          "file_ids": ids if i == len(parts) - 1 else []})
        root_id = root_id or post["id"]
        print("POSTED", post["id"], len(part), "chars,", len(post.get("file_ids") or []), "files")


if __name__ == "__main__":
    main()
