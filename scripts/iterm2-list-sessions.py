#!/usr/bin/env python3
import iterm2

async def main(connection):
    app = await iterm2.async_get_app(connection)
    for window in app.windows:
        print(f"window id={window.window_id}")
        for tab in window.tabs:
            print(f"  tab id={tab.tab_id}")
            for session in tab.sessions:
                print(f"    session id={session.session_id} name={session.name}")

iterm2.run_until_complete(main)
