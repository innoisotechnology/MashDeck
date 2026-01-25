#!/usr/bin/env bash
set -euo pipefail

APP_PATH="/Users/innoiso/Library/Developer/Xcode/DerivedData/iTerm2-depgpehrovledqeoudzntyollqjc/Build/Products/Development/iTerm2.app"
LOG_FILE="/tmp/iterm2-notify.log"

: > "$LOG_FILE"

open -n "$APP_PATH"

# Give iTerm2 time to launch
sleep 2

# Create a new window and run the OSC 9 notification test in it.
/usr/bin/osascript <<'APPLESCRIPT'
tell application "iTerm2"
    activate
    set newWindow to (create window with default profile)
    tell current session of newWindow
        write text "printf '\\033]9;Test notification\\007' > /dev/tty"
    end tell
end tell
APPLESCRIPT

# Give it time to process
sleep 1

echo "--- log tail ---"
tail -n 5 "$LOG_FILE" || true
