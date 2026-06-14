# Homelab Control Plane

A primary+failover LXC control plane on the Proxmox cluster ("Shipyard"),
provisioned by nemesis via OpenTofu (`environments/homelab` modules
`control_primary` / `control_failover`).

## Current state

| Role | Host | Proxmox node | IP | VMID | Status |
|------|------|--------------|----|------|--------|
| primary | tarkin | incomm (PVE 8) | 192.168.1.11 | 9101 | **LIVE** |
| failover | pellaeon | sienar | 192.168.1.12 | 9102 | **deferred** |

**pellaeon is not yet created:** sienar runs PVE 7.4, which cannot build Debian 12
containers. It will be provisioned after sienar is upgraded to PVE 8. Until then
the `control_nodes` inventory lists tarkin only.

## Daily use (drive from tarkin, not nemesis)

nemesis is a VM on sienar, so it goes down when sienar reboots. tarkin is on
incomm and survives that — operate from tarkin (or your workstation against it).

- SSH in: `ssh -o IdentitiesOnly=yes -i ~/.ssh/id_rsa root@192.168.1.11`
- Repo lives at `/opt/kuat-drive-yards` (remote: SSH deploy key, keys only).
- Run Ansible/OpenTofu there. Commit + push from tarkin.

## Keys (always keys, never a PAT)

- `/root/.ssh/id_rsa` — lo204 FLEET key, reaches the estate as lo204.
- `/root/.ssh/github_deploy` — per-node ed25519 GitHub DEPLOY key (write-enabled,
  registered with `gh repo deploy-key add ... --allow-write`).
- `/root/.ssh/config` pins both identities with `IdentitiesOnly yes`.

## Rebuild / bootstrap a control node

From nemesis (the bootstrap controller):

```
# provision (targeted - the env also declares k8s/mgmt/nginx we do NOT want)
~/.local/bin/tofu -chdir=environments/homelab apply -target=module.control_primary

# bootstrap: tooling + fleet key + deploy key
cd ansible
ansible-playbook playbooks/bootstrap_control_node.yml -i inventory/control_nodes.yml
# register the printed deploy key:
#   gh repo deploy-key add <pubkey-file> --repo rt-541/kuat-drive-yards --title <host> --allow-write
ansible-playbook playbooks/control_node_sync.yml -i inventory/control_nodes.yml
```

The failover node gets a 10-minute `git pull --ff-only` cron
(`control_role: failover`); the primary does not.

## Sync / failover model

- GitHub `master` is the single source of truth; only the active node pushes.
- The failover auto-pulls; promotion = `git -C /opt/kuat-drive-yards pull --ff-only`
  and carry on.

## Known follow-ons

- Baremetal-pinned HA DNS (Pi-hole pair) — a single Pi-hole on incomm caused a
  network-wide DNS outage during the 2026-06-03 cluster incident.
- sienar PVE 7→8 upgrade (paused; fix sienar's degraded LVM first).
- Docker-host onboarding: create lo204 on nemesis/devastator for full reach.
