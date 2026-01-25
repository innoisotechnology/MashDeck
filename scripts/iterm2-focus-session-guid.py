#!/usr/bin/env python3
import iterm2
import sys

if len(sys.argv) < 2:
    print("Usage: iterm2-focus-session-guid.py <session-guid>")
    sys.exit(1)

guid = sys.argv[1]

async def main(connection):
    app = await iterm2.async_get_app(connection)
    session = app.get_session_by_id(guid)
    if not session:
        print("Session not found")
        sys.exit(2)
    await session.async_activate()

iterm2.run_until_complete(main)
