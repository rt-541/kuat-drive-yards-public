#!/usr/bin/env python3
"""Attach (MASTER) or detach (BACKUP) the Discord notification across ALL
monitors on the LOCAL Kuma, so only the keepalived VIP holder alerts.

Called by the keepalived notify hook with "true" (MASTER) or "false".
Reads creds from /opt/kuma-config/creds ("url user pass").
"""
import sys
from uptime_kuma_api import UptimeKumaApi

WANT = sys.argv[1].lower() == "true"
with open("/opt/kuma-config/creds") as f:
    url, user, pw = f.read().split()
with UptimeKumaApi(url) as api:
    api.login(user, pw)
    discord_id = next((n["id"] for n in api.get_notifications() if n["name"] == "discord"), None)
    if discord_id is None:
        print("no discord notification yet")
        sys.exit(0)
    target = [discord_id] if WANT else []
    for m in api.get_monitors():
        api.edit_monitor(m["id"], notificationIDList=target)
    print("ok", "attached" if WANT else "detached")
