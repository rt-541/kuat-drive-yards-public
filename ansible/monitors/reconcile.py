#!/usr/bin/env python3
"""
kuma-reconcile: Dynamic container-monitor reconciler for the HA Uptime Kuma pair.

Runs locally on each Kuma LXC (kuma-sienar .13 / kuma-incomm .15).
- Registers nemesis + devastator as Docker Hosts (idempotent).
- Polls both docker socket-proxies for running containers.
- Adds docker-* monitors for containers that are running but not yet monitored.
- Removes docker-* monitors for containers that are no longer running.
- MASTER node (holds VIP 192.168.1.14 on eth0): attaches the 'discord' notification.
  BACKUP node: detaches (notificationIDList=[]) so only one node fires alerts.
"""

import json
import subprocess
import sys
from urllib.request import urlopen
from urllib.error import URLError

from uptime_kuma_api import UptimeKumaApi, MonitorType, DockerType

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------

CREDS_FILE = "/opt/kuma-config/creds"
VIP = "192.168.1.14"
VIP_IFACE = "eth0"

DOCKER_HOSTS = {
    "nemesis":    "tcp://192.168.1.214:2375",
    "devastator": "tcp://192.168.1.216:2375",
}

# Proxy base URLs for listing running containers
PROXY_URLS = {
    "nemesis":    "http://192.168.1.214:2375",
    "devastator": "http://192.168.1.216:2375",
}

# Container name suffixes/substrings to exclude (homelab sidecars + socket proxy)
EXCLUDE_SUFFIXES = ("-backup", "-discord", "-autoheal", "-logs")
EXCLUDE_SUBSTRINGS = ("socket-proxy",)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

def read_creds(path: str) -> tuple[str, str, str]:
    """Return (url, user, password) from the creds file."""
    with open(path) as f:
        parts = f.read().strip().split()
    return parts[0], parts[1], parts[2]


def is_master() -> bool:
    """Return True if this host currently holds the VIP."""
    try:
        result = subprocess.run(
            ["ip", "-4", "addr", "show", VIP_IFACE],
            capture_output=True, text=True, timeout=5
        )
        return VIP in result.stdout
    except Exception as e:
        print(f"[WARN] could not determine VIP status: {e} — assuming BACKUP")
        return False


def get_running_containers(host: str) -> list[str]:
    """
    Fetch running container names from the docker socket proxy.
    Returns a list of sanitised names (leading '/' stripped).
    Skips the host gracefully on network error.
    """
    url = f"{PROXY_URLS[host]}/v1.41/containers/json"
    try:
        with urlopen(url, timeout=10) as resp:
            containers = json.loads(resp.read())
    except URLError as e:
        print(f"[WARN] cannot reach {host} proxy at {url}: {e} — skipping")
        return []
    except Exception as e:
        print(f"[WARN] unexpected error fetching {host} containers: {e} — skipping")
        return []

    names = []
    for c in containers:
        raw_names = c.get("Names", [])
        # Names is a list; take first entry, strip leading '/'
        if not raw_names:
            continue
        name = raw_names[0].lstrip("/")

        # Exclude sidecars and socket-proxy
        if any(name.endswith(sfx) for sfx in EXCLUDE_SUFFIXES):
            continue
        if any(sub in name for sub in EXCLUDE_SUBSTRINGS):
            continue

        names.append(name)

    return names


def ensure_docker_hosts(api: UptimeKumaApi) -> dict[str, int]:
    """
    Ensure 'nemesis' and 'devastator' Docker Hosts are registered.
    Returns a dict of {name: docker_host_id}.
    """
    existing = {h["name"]: h["id"] for h in api.get_docker_hosts()}
    host_ids = {}

    for name, daemon in DOCKER_HOSTS.items():
        if name in existing:
            host_ids[name] = existing[name]
            print(f"[docker-host] {name} already registered (id={existing[name]})")
        else:
            result = api.add_docker_host(
                name=name,
                dockerType=DockerType.TCP,
                dockerDaemon=daemon,
            )
            new_id = result["id"]
            host_ids[name] = new_id
            print(f"[docker-host] registered {name} -> {daemon} (id={new_id})")

    return host_ids


def get_discord_notif_id(api: UptimeKumaApi) -> int | None:
    """Return the ID of the 'discord' notification, or None if not found."""
    for n in api.get_notifications():
        if n["name"] == "discord":
            return n["id"]
    print("[WARN] 'discord' notification not found in Kuma — notifications will not be attached")
    return None


# ---------------------------------------------------------------------------
# Main reconcile logic
# ---------------------------------------------------------------------------

def reconcile():
    url, user, password = read_creds(CREDS_FILE)
    master = is_master()
    role = "MASTER" if master else "BACKUP"
    print(f"[info] Role: {role} (VIP {VIP} {'IS' if master else 'NOT'} on {VIP_IFACE})")

    api = UptimeKumaApi(url)
    try:
        api.login(user, password)
    except Exception as e:
        print(f"[ERROR] cannot log in to Kuma at {url}: {e}")
        sys.exit(1)

    try:
        discord_id = get_discord_notif_id(api)
        host_ids = ensure_docker_hosts(api)

        # --- Build desired monitor set ---
        desired: dict[str, tuple[int, str]] = {}  # monitor_name -> (docker_host_id, container_name)
        container_counts: dict[str, int] = {}

        for host, host_id in host_ids.items():
            containers = get_running_containers(host)
            container_counts[host] = len(containers)
            print(f"[info] {host}: {len(containers)} running containers: {containers}")
            for cname in containers:
                monitor_name = f"docker-{host}-{cname}"
                desired[monitor_name] = (host_id, cname)

        # --- Fetch existing monitors ---
        all_monitors = api.get_monitors()
        existing_docker = {
            m["name"]: m
            for m in all_monitors
            if m["name"].startswith("docker-")
        }

        added = 0
        removed = 0
        kept = 0
        notif_updated = 0

        # --- ADD missing monitors ---
        for mname, (host_id, cname) in desired.items():
            if mname not in existing_docker:
                notif_list = [discord_id] if (master and discord_id is not None) else []
                api.add_monitor(
                    type=MonitorType.DOCKER,
                    name=mname,
                    docker_container=cname,
                    docker_host=host_id,
                    maxretries=2,
                    notificationIDList=notif_list,
                )
                notif_flag = f" [discord={discord_id}]" if notif_list else " [no notif]"
                print(f"[ADD] {mname}{notif_flag}")
                added += 1
            else:
                # Monitor exists — reconcile notification attachment
                existing_m = existing_docker[mname]
                # notificationIDList is a plain list of int IDs
                raw_notifs = existing_m.get("notificationIDList") or []
                if isinstance(raw_notifs, dict):
                    current_notif_ids = [int(k) for k in raw_notifs.keys()]
                else:
                    current_notif_ids = [int(x) for x in raw_notifs]

                if master and discord_id is not None:
                    desired_notifs = [discord_id]
                    if current_notif_ids != desired_notifs:
                        api.edit_monitor(existing_m["id"], notificationIDList=desired_notifs)
                        print(f"[NOTIF-ATTACH] {mname} -> discord={discord_id}")
                        notif_updated += 1
                else:
                    # BACKUP: ensure no notifications
                    if current_notif_ids:
                        api.edit_monitor(existing_m["id"], notificationIDList=[])
                        print(f"[NOTIF-DETACH] {mname} (backup role)")
                        notif_updated += 1

                kept += 1

        # --- REMOVE stale monitors ---
        for mname, monitor in existing_docker.items():
            if mname not in desired:
                api.delete_monitor(monitor["id"])
                print(f"[REMOVE] {mname} (container gone)")
                removed += 1

        # --- Summary ---
        print()
        print("=" * 60)
        print(f"Reconcile complete [{role}]")
        for host, count in container_counts.items():
            print(f"  {host}: {count} running containers")
        print(f"  monitors added:         {added}")
        print(f"  monitors removed:       {removed}")
        print(f"  monitors kept:          {kept}")
        print(f"  notification updates:   {notif_updated}")
        print(f"  discord notif attached: {'yes (MASTER)' if master else 'no (BACKUP)'}")
        print("=" * 60)

    finally:
        api.disconnect()


if __name__ == "__main__":
    reconcile()
