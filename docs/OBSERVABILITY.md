# HA Observability Stack (Prometheus + Grafana)

Host-health / capacity / disk-SMART metrics, dashboards, and metric alerting —
complementing Uptime Kuma (up/down). Pinned to baremetal LXCs, HA pair.

## Topology

| LXC | Node | IP | VMID | keepalived | Runs |
|-----|------|----|------|-----------|------|
| obs-sienar | sienar | 192.168.1.16 | 9401 | MASTER (150) | Prometheus, Alertmanager, Grafana, pve-exporter |
| obs-incomm | incomm | 192.168.1.18 | 9402 | BACKUP (100) | (same — redundant) |

- **keepalived VIP `192.168.1.17`** (VRID 55) → `grafana.rt-541.io` (Traefik → VIP, LAN-only).
- Each LXC scrapes independently (redundant HA). Grafana queries its **local** Prometheus.
- **Alertmanager cluster** (`:9094` gossip, 2 peers) **dedupes** → exactly one Discord alert.
- LXC nameserver = Pi-hole VIP `192.168.1.2` (local resolution).

## Ports

prometheus 9090 · alertmanager 9093 (+9094 cluster) · grafana 3000 · pve-exporter 9221 (local) · node_exporter 9100 · smartctl_exporter 9633.

## Scrape targets (all `up`)

- **node** — 192.168.1.5, .6 (PVE hosts, apt `prometheus-node-exporter`), .214, .216 (docker hosts, `prom/node-exporter` container in `homelab-config/<host>/composed-apps/node-exporter/`).
- **smartctl** — .5, .6 (binary `smartctl_exporter` 0.14.0, systemd, root). 13 disks.
- **pve** — .5, .6 via the local pve-exporter using PVE API token `monitoring@pve!prom` (PVEAuditor, read-only).
- **kuma-sienar / kuma-incomm** — .13/.15 `:3001/metrics`, basic_auth (per-instance Kuma API key `prometheus`).

## Where things live (kuat-drive-yards)

- LXCs: `environments/homelab/main.tf` (`obs_primary`/`obs_secondary`).
- Stack install: `ansible/playbooks/setup_observability.yml`.
- Configs: `ansible/observability/{prometheus.yml.j2, alert.rules.yml, alertmanager.yml.j2, pve.yml.j2}`.
- Grafana provisioning: `ansible/observability/grafana/{datasource.yml, dashboards.yml, dashboards/*.json}` (Node Exporter Full 1860, Proxmox 10347, smartctl 22604).
- keepalived: `ansible/playbooks/files/keepalived-obs.conf.j2`.
- LXC systemd hardening drop-ins (`prometheus`/`grafana-server`) are codified in the playbook (Debian's hardened units need them disabled under LXC).

## Re-run / update

```bash
cd ansible
OBS_DISCORD_WEBHOOK='<webhook>' ansible-playbook playbooks/setup_observability.yml \
  -i inventory/observability.yml \
  -e "pve_token=<token> grafana_admin_pw=<pw> kuma_sienar_key=<k1> kuma_incomm_key=<k2>"
```
Secrets are passed at runtime only — never committed (the `.j2` files hold `{{ vars }}`).

## Alerts (Prometheus rules → Alertmanager dedupe → Discord)

ExporterDown (`up==0` 5m) · DiskFull (>85% 10m) · MemoryHigh (>90% 10m) · SmartFailing (`smartctl_device_smart_status==0`) · PveStorageHigh (>90% 10m). Webhook = the nemesis-bot Discord webhook.

## Access

`https://grafana.rt-541.io` (LAN-only). Admin password set via `GF_SECURITY_ADMIN_PASSWORD` in `/etc/default/grafana-server`. Prometheus/Alertmanager are internal (not Traefik-exposed).

## Pending / manual

- **Canvas topology dashboard** — build in the Grafana UI (New → Canvas; bind elements to `up{...}` / load). Not provisioned as JSON.
