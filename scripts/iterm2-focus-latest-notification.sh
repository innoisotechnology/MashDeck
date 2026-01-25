#!/usr/bin/env bash
set -euo pipefail

LOG_FILE="${1:-/tmp/iterm2-notify.log}"
MAX_ITEMS=10

if [[ ! -f "$LOG_FILE" ]]; then
  echo "Log not found: $LOG_FILE" >&2
  exit 1
fi

python3 - "$LOG_FILE" <<'PY'
import json
import os
import subprocess
import sys
from datetime import datetime
from pathlib import Path

log_file = sys.argv[1] if len(sys.argv) > 1 else "/tmp/iterm2-notify.log"
max_items = int(os.environ.get("ITERM2_NOTIFY_MAX", "10"))

if not os.path.exists(log_file):
    print(f"Log not found: {log_file}", file=sys.stderr)
    sys.exit(1)

items = []
with open(log_file, "r", encoding="utf-8") as f:
    for line in f:
        line = line.strip()
        if not line:
            continue
        try:
            obj = json.loads(line)
        except json.JSONDecodeError:
            continue
        if not all(k in obj for k in ("windowIndex", "tabIndex", "viewIndex")):
            continue
        title = (obj.get("title") or "").strip() or "Notification"
        body = (obj.get("body") or "").strip()
        ts = obj.get("timestamp")
        when = ""
        if isinstance(ts, (int, float)):
            when = datetime.fromtimestamp(ts).strftime("%H:%M:%S")
        session = (obj.get("sessionName") or "").strip()
        session_guid = (obj.get("sessionGuid") or "").strip()
        items.append({
            "title": title,
            "body": body,
            "when": when,
            "windowIndex": int(obj["windowIndex"]),
            "tabIndex": int(obj["tabIndex"]),
            "viewIndex": int(obj["viewIndex"]),
            "session": session,
            "sessionGuid": session_guid,
        })

if not items:
    print("No navigable notifications found.")
    sys.exit(2)

items = items[-max_items:][::-1]

print("\nRecent notifications:\n")
for i, item in enumerate(items, 1):
    loc = f"w{item['windowIndex']} t{item['tabIndex']} v{item['viewIndex']}"
    session = f"{item['session']}" if item['session'] else ""
    when = f"[{item['when']}] " if item['when'] else ""
    guid = item['sessionGuid'] or ""
    guid_display = guid if guid else "(no guid)"
    detail = item['body'][:80] + ("…" if len(item['body']) > 80 else "")
    line = f"{i:>2}) {when}{item['title']} — {session} {loc}"
    line += f"\n    guid: {guid_display}"
    if detail:
        line += f"\n    {detail}"
    print(line)

try:
    tty = open("/dev/tty", "r")
except Exception:
    tty = sys.stdin

has_iterm2_module = False
try:
    import iterm2  # type: ignore
    has_iterm2_module = True
except Exception:
    has_iterm2_module = False

while True:
    sys.stdout.write("\nEnter number to focus (or q to quit): ")
    sys.stdout.flush()
    choice = tty.readline()
    if not choice:
        sys.exit(0)
    choice = choice.strip()
    if choice.lower() in ("q", "quit", "exit", ""):
        sys.exit(0)
    if not choice.isdigit():
        print("Please enter a number.")
        continue
    idx = int(choice)
    if idx < 1 or idx > len(items):
        print("Out of range.")
        continue
    item = items[idx - 1]
    window_number = item["windowIndex"] + 1
    tab_number = item["tabIndex"] + 1
    session_guid = item["sessionGuid"]

    if session_guid and has_iterm2_module:
        code = subprocess.run([
            sys.executable,
            "-c",
            """
import iterm2, sys
session_guid = sys.argv[1]
status = 2

async def main(connection):
    global status
    app = await iterm2.async_get_app(connection)
    session = app.get_session_by_id(session_guid)
    if session:
        await session.async_activate()
        status = 0
    else:
        status = 3

iterm2.run_until_complete(main)
sys.exit(status)
""",
            session_guid
        ], capture_output=True, text=True)
        if code.returncode == 0:
            sys.exit(0)
        else:
            err = code.stderr.strip() or code.stdout.strip()
            if err:
                print(err)

    script = f'''
    tell application "iTerm2"
        activate
        try
            set w to window {window_number}
            set t to tab {tab_number} of w
            select t
        end try
    end tell
    '''
    subprocess.run(["/usr/bin/osascript", "-e", script], check=False)
    sys.exit(0)
PY
