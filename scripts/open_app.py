r"""Open a Windows application or a folder in the background, for ai-operator's computer_use.

Why: computer_use can only act on windows that are already open. CUA Driver itself can start a program without taking
the screen or the keyboard focus from the person at the PC; this script calls it and prints the new window.

  python F:\AI-local-workspace\scripts\open_app.py Calculator
  python F:\AI-local-workspace\scripts\open_app.py F:\AI-local-workspace\runtime\jobs      (a folder: opens File Explorer)
  python F:\AI-local-workspace\scripts\open_app.py notepad++ "F:\some file.txt"            (program and arguments)

Then: computer_use action=capture mode=som pid=<pid> window_id=<window_id>. Standard library only.
"""
import glob
import json
import os
import re
import subprocess
import sys
import threading
import time

TOOLS = r"F:\AI-local-workspace\runtime\hermes\tools"
# Shells and script hosts are refused: the agent has a terminal tool with its own approval rules for commands.
SHELLS = re.compile(r"(?i)^(cmd|powershell|pwsh|wt|wsl|bash|sh|wscript|cscript|mshta|rundll32|regsvr32|reg|regedit|msiexec|windowsterminal|windows terminal|terminal|command prompt)(\.exe)?$")


def driver():
    found = glob.glob(os.path.join(TOOLS, "cua-driver-*", "cua-driver.exe"))
    if not found:
        raise SystemExit("cua-driver not found under " + TOOLS)
    return max(found, key=lambda p: [int(n) for n in re.findall(r"\d+", os.path.basename(os.path.dirname(p)).split("-win")[0])])


class Driver:
    """One short-lived `cua-driver mcp` process, spoken to over stdio: no background service stays behind."""

    def __init__(self):
        env = dict(os.environ, CUA_DRIVER_RS_TELEMETRY_ENABLED="0")
        self.p = subprocess.Popen([driver(), "mcp"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, env=env, creationflags=0x08000000)
        threading.Timer(75, self.p.kill).start()   # never hang the agent
        self.n = 0
        self.rpc("initialize", {"protocolVersion": "2025-06-18", "capabilities": {}, "clientInfo": {"name": "open_app", "version": "1"}})
        self.send({"jsonrpc": "2.0", "method": "notifications/initialized"})

    def send(self, message):
        self.p.stdin.write((json.dumps(message) + "\n").encode("utf-8"))
        self.p.stdin.flush()

    def rpc(self, method, params):
        self.n += 1
        self.send({"jsonrpc": "2.0", "id": self.n, "method": method, "params": params})
        for line in self.p.stdout:
            try:
                m = json.loads(line)
            except ValueError:
                continue
            if m.get("id") == self.n:
                if "error" in m:
                    raise SystemExit("FAILED %s: %s" % (method, json.dumps(m["error"])[:300]))
                return m["result"]
        raise SystemExit("FAILED: cua-driver stopped answering")

    def call(self, tool, args):
        r = self.rpc("tools/call", {"name": tool, "arguments": args})
        text = " ".join(c.get("text", "") for c in r.get("content", []))
        if r.get("isError"):
            raise SystemExit("FAILED %s: %s" % (tool, text[:400]))
        if r.get("structuredContent"):
            return r["structuredContent"]
        return json.JSONDecoder().raw_decode(text[text.find("{"):])[0] if "{" in text else {}


def windows(d):
    return {w["window_id"]: w for w in d.call("list_windows", {}).get("windows", [])}


def main():
    sys.stdout.reconfigure(encoding="utf-8")
    if len(sys.argv) < 2:
        raise SystemExit(__doc__)
    target, extra = sys.argv[1], sys.argv[2:]
    if SHELLS.match(os.path.basename(target)) or target.lower().endswith((".bat", ".cmd", ".ps1", ".vbs", ".js", ".lnk", ".reg", ".msi", ".hta")):
        raise SystemExit("REFUSED: open_app does not start shells, scripts or installers")
    d = Driver()
    before = windows(d)
    if os.path.isdir(target):
        args = {"path": r"C:\Windows\explorer.exe", "additional_arguments": [os.path.abspath(target)]}
    elif os.path.isfile(target):
        args = {"path": os.path.abspath(target), "additional_arguments": extra}
    else:
        args = {"name": target, "additional_arguments": extra}
    started = d.call("launch_app", {k: v for k, v in args.items() if v})
    fresh = []
    for _ in range(12):
        now = windows(d)
        fresh = [w for i, w in now.items() if i not in before and (w.get("title") or "").strip()]
        if fresh:
            break
        time.sleep(0.7)
    if not fresh:   # a program that keeps one window: it was open before
        ids = {w["window_id"] for w in started.get("windows") or []}
        fresh = [w for i, w in now.items() if i in ids]
    if not fresh:
        raise SystemExit("Started, but no new window appeared. Look with computer_use action=list_windows.")
    d.p.kill()
    for w in fresh:
        print("OPENED pid=%s window_id=%s title=%r app=%s" % (w.get("pid"), w["window_id"], w.get("title"), w.get("app_name")))


if __name__ == "__main__":
    try:
        main()
    except SystemExit as e:
        print(e.code if e.code is not None else "", flush=True)
        os._exit(1 if e.code else 0)
    sys.stdout.flush()
    os._exit(0)
