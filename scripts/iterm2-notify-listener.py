#!/usr/bin/env python3
import json
import os
import sys
import time
from datetime import datetime

LOG_FILE = os.environ.get("IT2_NOTIFICATION_LOG", "/tmp/iterm2-notify.log")
if len(sys.argv) > 1:
    LOG_FILE = sys.argv[1]

os.makedirs(os.path.dirname(LOG_FILE), exist_ok=True)

if not os.path.exists(LOG_FILE):
    open(LOG_FILE, "a", encoding="utf-8").close()

print(f"Listening for iTerm2 notifications in {LOG_FILE}")
print("Press Ctrl+C to stop.")

with open(LOG_FILE, "r", encoding="utf-8") as f:
    f.seek(0, os.SEEK_END)
    while True:
        line = f.readline()
        if not line:
            time.sleep(0.2)
            continue
        line = line.strip()
        if not line:
            continue
        try:
            payload = json.loads(line)
            ts = payload.get("timestamp")
            if isinstance(ts, (int, float)) and ts > 0:
                ts_str = datetime.fromtimestamp(ts).strftime("%Y-%m-%d %H:%M:%S")
            else:
                ts_str = datetime.now().strftime("%Y-%m-%d %H:%M:%S")
            title = payload.get("title", "")
            body = payload.get("body", "")
            session_name = payload.get("sessionName", "")
            window_index = payload.get("windowIndex")
            tab_index = payload.get("tabIndex")
            view_index = payload.get("viewIndex")

            header = f"[{ts_str}] {title}".strip()
            if session_name:
                header += f" — {session_name}"
            if window_index is not None:
                header += f" (w{window_index} t{tab_index} v{view_index})"
            print(header)
            if body:
                print(f"  {body}")
            print()
        except Exception:
            print(f"[raw] {line}\n")
