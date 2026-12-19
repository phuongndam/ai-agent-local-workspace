r"""Post a reply as ai-lead into a thread of the team channel (~ai-team), from a text/markdown file.

Why: Hermes cron delivery to `mattermost:<channel>:<root>` fails with 403 (the Mattermost plugin has no target
parser, so "channel:root" is sent as the channel id). Relayed jobs run with --deliver local and post their
progress / final report with this script instead. The bot token stays in config\hermes\mattermost.local.env;
it is never printed. Share codes (qsc_...) in the text are masked.

  python F:\AI-local-workspace\scripts\mm_reply.py --root <post id of the thread> --file report.md
"""
import argparse
import json
import re
import sys
import urllib.error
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
    ap.add_argument("--root", required=True, help="post id of the thread's first message")
    ap.add_argument("--file", required=True, help="UTF-8 text / markdown to post")
    args = ap.parse_args()
    env = load_env()
    root = api(env, "GET", f"posts/{args.root}")
    if root.get("channel_id") != env.get("MATTERMOST_TEAM_CHANNEL"):
        sys.exit("REFUSED: that thread is not in the team channel")
    root_id = root.get("root_id") or root["id"]
    text = re.sub(r"qsc_[A-Za-z0-9_\-]+", "qsc_***", open(args.file, encoding="utf-8-sig").read()).strip()
    if not text:
        sys.exit("EMPTY: nothing to post")
    for part in chunks(text):
        post = api(env, "POST", "posts", {"channel_id": root["channel_id"], "root_id": root_id, "message": part})
        print("POSTED", post["id"], len(part), "chars")


if __name__ == "__main__":
    main()
