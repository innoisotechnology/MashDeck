#!/usr/bin/env bash
set -euo pipefail

GUID="${1:-}"
if [[ -z "$GUID" ]]; then
  echo "Usage: $0 <session-guid>" >&2
  exit 1
fi

/usr/bin/osascript <<APPLESCRIPT
set targetGuid to "$GUID"

tell application "iTerm2"
    activate
    set found to false
    repeat with w in windows
        repeat with t in tabs of w
            repeat with s in sessions of t
                if id of s is targetGuid then
                    set found to true
                    try
                        select t
                    end try
                    try
                        set current session of t to s
                    end try
                    try
                        select s
                    end try
                    return
                end if
            end repeat
        end repeat
    end repeat
end tell

if found is false then
    display dialog "Session GUID not found: " & targetGuid buttons {"OK"}
end if
APPLESCRIPT
