#!/usr/bin/env python3
"""Apply the homelab monitor set to one Uptime Kuma instance (idempotent).

Usage:
  monitors.py <url> <user> <password> [discord_webhook]

If discord_webhook is given, ensures a 'discord' notification exists and attaches
it to every monitor. Without it, just ensures the monitors exist (run again later
with the webhook to turn on alerting).

Game server notes (all on nemesis = 192.168.1.214):
  - Uptime Kuma 1.23.17 bundles gamedig 4.2.0 (Nov 2023). Games released after that
    (palworld, enshrouded, factorio query, abioticfactor) have no valid gamedig ID in
    this version. Those are monitored via TCP PORT where a TCP port exists; UDP-only
    servers with no gamedig support have no reliable synthetic probe and are omitted.
  - game-zomboid-tcp / game-factorio-tcp both check 192.168.1.214:27015 (Steam query /
    RCON port shared between the two apps; only one runs at a time).
  - corekeeper 1-3: UDP-only Steam query port, no TCP, no gamedig support — PORT checks
    will be ECONNREFUSED when server is down; useful only to confirm TCP reachability.
  - No reliable probe for: palworld, palworld-2, enshrouded, abiotic-factor (UDP-only,
    gamedig 4.2.0 doesn't know these games).
"""
import sys
from uptime_kuma_api import UptimeKumaApi, MonitorType, NotificationType

URL = sys.argv[1]
USER = sys.argv[2]
PASSWORD = sys.argv[3]
DISCORD_WEBHOOK = sys.argv[4] if len(sys.argv) > 4 and sys.argv[4] not in ("", "none") else None

GAME_HOST = "192.168.1.214"

MONITORS = [
    ("http", "about",      dict(url="https://about.rt-541.io/")),
    ("http", "analytics",  dict(url="https://analytics.rt-541.io/script.js")),
    ("http", "logs",       dict(url="https://logs.rt-541.io/")),
    ("http", "plex",       dict(url="https://plex.rt-541.io/identity")),
    ("http", "traefik",    dict(url="https://proxy.rt-541.io/", accepted_statuscodes=["200-299", "401"])),
    ("ping", "sienar",     dict(hostname="192.168.1.5")),
    ("ping", "incomm",     dict(hostname="192.168.1.6")),
    ("ping", "nemesis",    dict(hostname="192.168.1.214")),
    ("ping", "devastator", dict(hostname="192.168.1.216")),
    ("ping", "tarkin",     dict(hostname="192.168.1.11")),
    ("ping", "pellaeon",   dict(hostname="192.168.1.12")),
    ("port", "dns-vip-53", dict(hostname="192.168.1.2", port=53)),
    ("port", "dns-incomm", dict(hostname="192.168.1.3", port=53)),
    ("port", "dns-sienar", dict(hostname="192.168.1.4", port=53)),
]
TYPE_MAP = {"http": MonitorType.HTTP, "ping": MonitorType.PING, "port": MonitorType.PORT}

# Game server monitors. Each entry: (name, MonitorType, kwargs_dict)
# gamedig IDs valid in gamedig 4.2.0 (bundled in Kuma 1.23.17):
#   valheim, minecraft, vrising, projectzomboid
# NOT valid in 4.2.0 (added later): palworld, enshrouded, factorio, abioticfactor
#   -> those fall back to TCP PORT where possible, or are omitted if UDP-only.
GAMES = [
    # Valheim: gamedig 'valheim', query port = game+1 = 2457
    ("game-valheim",          MonitorType.GAMEDIG, {"game": "valheim",        "hostname": GAME_HOST, "port": 2457}),
    # Project Zomboid: gamedig 'projectzomboid' NOT in 4.2.0; TCP RCON/Steam port 27015
    ("game-zomboid-tcp",      MonitorType.PORT,    {"hostname": GAME_HOST, "port": 27015}),
    # Minecraft servers: gamedig 'minecraft', TCP 25565/25566/25567
    ("game-mc-atm10",         MonitorType.GAMEDIG, {"game": "minecraft",      "hostname": GAME_HOST, "port": 25565}),
    ("game-mc-atm9-creative", MonitorType.GAMEDIG, {"game": "minecraft",      "hostname": GAME_HOST, "port": 25566}),
    ("game-mc-atm9-survival", MonitorType.GAMEDIG, {"game": "minecraft",      "hostname": GAME_HOST, "port": 25567}),
    # Factorio: 'factorio' gamedig ID NOT in 4.2.0; TCP Steam query port 27015
    ("game-factorio-tcp",     MonitorType.PORT,    {"hostname": GAME_HOST, "port": 27015}),
    # V Rising: gamedig 'vrising', UDP 9876
    ("game-vrising",          MonitorType.GAMEDIG, {"game": "vrising",        "hostname": GAME_HOST, "port": 9876}),
    # Core Keeper x3: UDP-only, no gamedig support; TCP PORT check (best-effort, will ECONNREFUSED when down)
    ("game-corekeeper",       MonitorType.PORT,    {"hostname": GAME_HOST, "port": 27018}),
    ("game-corekeeper2",      MonitorType.PORT,    {"hostname": GAME_HOST, "port": 27019}),
    ("game-corekeeper3",      MonitorType.PORT,    {"hostname": GAME_HOST, "port": 27020}),
    # Palworld x2: 'palworld' NOT in gamedig 4.2.0, UDP-only (8211/8212) — NO RELIABLE PROBE
    # Enshrouded:   'enshrouded' NOT in gamedig 4.2.0, UDP-only (15637) — NO RELIABLE PROBE
    # Abiotic Factor: 'abioticfactor' NOT in gamedig 4.2.0, UDP-only (27016) — NO RELIABLE PROBE
]

with UptimeKumaApi(URL) as api:
    try:
        api.setup(USER, PASSWORD)   # no-op if already set up
        print("admin setup done")
    except Exception as e:
        print(f"setup skipped ({e})")
    api.login(USER, PASSWORD)

    notif_id = None
    if DISCORD_WEBHOOK:
        notifs = {n["name"]: n["id"] for n in api.get_notifications()}
        if "discord" in notifs:
            notif_id = notifs["discord"]
        else:
            api.add_notification(name="discord", type=NotificationType.DISCORD,
                                 isDefault=True, discordWebhookUrl=DISCORD_WEBHOOK)
            notif_id = {n["name"]: n["id"] for n in api.get_notifications()}["discord"]

    existing = {m["name"]: m for m in api.get_monitors()}

    # Apply standard monitors
    for mtype, name, kw in MONITORS:
        if name in existing:
            if notif_id is not None:
                api.edit_monitor(existing[name]["id"], notificationIDList=[notif_id])
                print(f"attach discord -> {name}")
            else:
                print(f"skip {name} (exists)")
            continue
        kwargs = dict(type=TYPE_MAP[mtype], name=name, maxretries=2, **kw)
        if notif_id is not None:
            kwargs["notificationIDList"] = [notif_id]
        api.add_monitor(**kwargs)
        print(f"added {name}")

    # Apply game server monitors
    for name, mtype, kw in GAMES:
        if name in existing:
            if notif_id is not None:
                api.edit_monitor(existing[name]["id"], notificationIDList=[notif_id])
                print(f"attach discord -> {name}")
            else:
                print(f"skip {name} (exists)")
            continue
        kwargs = dict(type=mtype, name=name, maxretries=2, **kw)
        if notif_id is not None:
            kwargs["notificationIDList"] = [notif_id]
        api.add_monitor(**kwargs)
        print(f"added {name}")

print("done")
