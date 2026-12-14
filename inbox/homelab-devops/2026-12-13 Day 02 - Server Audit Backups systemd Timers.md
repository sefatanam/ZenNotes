---
date: 2026-12-13
day: 2
topic: Full server audit, DevOps roadmap, backup design, systemd services and timers
tags: [homelab, linux, devops, ubuntu]
status: in-progress
---

# Day 02 — Audit the server, plan the path, start automating

**Machine:** `anam`, Ubuntu 26.04.1 LTS, kernel 7.0, i5-4570 (4 cores, no HT), 11 GiB RAM, 4 GiB swap, Samsung 850 EVO 250 GB (163 GB free), VT-x + `/dev/kvm` available
**Goal:** Know exactly what's running and what's risky, pick a learning roadmap, learn how backups should work, write my first systemd unit + timer.

## 1. Audit — how to inventory a server

```bash
cat /etc/os-release; uname -a
lscpu | grep -E 'Model name|^CPU\(s\)|Virtualization'
free -h; df -hT -x tmpfs -x squashfs; lsblk
systemd-detect-virt; ls /dev/kvm          # bare metal? can I run VMs?
ss -tulpn                                  # every listening port
systemctl list-units --type=service --state=running
systemctl --failed
systemctl list-timers                      # scheduled jobs
docker ps -a; docker system df
tailscale status; tailscale serve status
apt list --upgradable | wc -l
journalctl -p err -b
```

**What's on this box**

| Thing | Detail |
| --- | --- |
| Immich | 4 containers (server, ML, Postgres, Valkey) on **rootless** Docker, `~/immich-app`, port 2283 |
| Jellyfin | apt package, port 8096 (+ UDP 7359 discovery) |
| Ollama | `127.0.0.1:11434`, models phi4-mini-reasoning |
| Tailscale | Funnel on → public `https://ubuntu-desktop.tail9552bc.ts.net` (`/immich` → 2283, `/` and `/python` → 8080, nothing on 8080) |
| glances | `-B 127.0.0.1` (local only) |
| Desktop leftovers | GDM, CUPS, Bluetooth, ModemManager, snaps |
| Wi-Fi | USB dongle `rtw88_8821cu` (coex timeouts in the log) |

**Findings**
- 🔴 No backups. Photos (19 GB, 16 GB originals) + DB on one old SSD. `restic` installed but unused.
- 🔴 Tailscale **Funnel** = public internet, not just tailnet. `/immich` returned 200 from outside. Private sharing = `tailscale serve`; off = `sudo tailscale funnel reset`.
- 🔴 411 pending apt updates (unattended-upgrades only does security).
- 🟡 Jellyfin/Immich bind `0.0.0.0` → confirm ufw only allows LAN + tailscale.
- 🟡 `~/immich-app/.env` is `664` with DB password → `chmod 600`.
- 🟡 Immich uses floating tag `v3` → pin an exact version.
- 🟢 SSH key-only + no root, ufw enabled, rootless Docker, dotfiles in git.

> Gotcha: **Docker-published ports can bypass ufw** (rootful Docker writes its own iptables rules). Rootless Docker behaves differently (rootlesskit owns the port). Research & write this up.

> Gotcha: Funnel ≠ Serve. Funnel exposes to the whole internet. Know which one you turned on.

## 2. Roadmap — how far this box can go

4 cores / 11 GiB / KVM is enough for k3s or kind + 2–3 small VMs + a Prometheus/Grafana stack (stop Ollama + Immich ML while labbing). Only gap: cloud → AWS free tier.

| # | Project | Skill |
| --- | --- | --- |
| 1 | Backups: restic + systemd timer + restore test | Linux, systemd, DR |
| 2 | Rewrite `health.sh` (strict mode, thresholds, ntfy alerts, timer) | Bash, automation |
| 3 | Ansible: KVM VMs + playbook that rebuilds this server | Config management |
| 4 | Terraform (libvirt provider, then AWS) | IaC |
| 5 | CI/CD: Dockerize cinevault, GitHub Actions, Trivy, GHCR, self-hosted runner | Containers, pipelines |
| 6 | Prometheus, node_exporter, cAdvisor, Grafana, Loki + alerts | Observability |
| 7 | k3s across VMs, Immich via Helm, ingress, cert-manager, Argo CD | Kubernetes, GitOps |
| 8 | Break it on purpose + post-mortems | Troubleshooting |

Order: 1 → 2 → 3 → 5 → 6 → 7 (4 alongside). Certs: RHCSA/LFCS, then CKA. Every phase = a GitHub repo with a README = portfolio.

## 3. Backup design — what to back up

| Path | Back up? | Why |
| --- | --- | --- |
| `library/immich/upload/` | ✅ | original photos, irreplaceable |
| `library/immich/library/`, `profile/` | ✅ | small, user data |
| DB as a **dump** | ✅ | albums, faces, users, metadata |
| `thumbs/`, `encoded-video/` | ❌ | regenerable (saves 3.4 GB) |
| raw `postgres/` folder | ❌ never | copying a live DB's files = corrupt backup |

```bash
mkdir -p ~/backups/immich-db
docker exec -t immich_postgres pg_dumpall --clean --if-exists --username=postgres \
  | gzip > ~/backups/immich-db/dump-$(date +%F).sql.gz
zcat ~/backups/immich-db/dump-*.sql.gz | grep -c 'CREATE TABLE'
```

- **3-2-1 rule:** 3 copies, 2 media types, 1 offsite.
- Destination options: Backblaze B2 (~$0.10/mo for 19 GB, truly offsite), Mac over Tailscale SFTP, or my **Samsung T7 Shield 2 TB** (exFAT).

**One-time copy to the T7 (T7 plugged into the Mac → pull over SSH):**
```bash
# on the Mac, not inside SSH
T7="/Volumes/T7 Shield"; SRV=ubuntu
rsync -rtvh --progress "$SRV:immich-app/library/immich/" "$T7/immich-backup/library/"
rsync -rtvh "$SRV:backups/immich-db/" "$T7/immich-backup/db/"
scp "$SRV:immich-app/docker-compose.yml" "$SRV:immich-app/.env" "$T7/immich-backup/"
rsync -rtc --dry-run --itemize-changes "$SRV:immich-app/library/immich/" "$T7/immich-backup/library/"   # no output = identical
```

> Gotcha: use `-rt` not `-a` on exFAT (it can't store Linux owners/permissions). macOS rsync has no `--info=progress2` → use `--progress` or `brew install rsync`.

> Gotcha: trailing `/` on the source = copy the *contents*, not the folder itself.

> Concept: **pull backup** — the backup machine fetches from the server, so a hacked server has no credentials to delete backups.

> Concept: rsync = mirror, not a backup. A deleted/corrupted photo gets mirrored too. Versioned backups (restic snapshots) fix that.

## 4. Lesson 1 — systemd service + timer

- **Unit** = anything systemd manages. `.service` = *what* to run, `.timer` = *when* (cron replacement).
- **User units** live in `~/.config/systemd/user/`, run as me, no sudo. Linger is on (`loginctl show-user apple -p Linger`) → they run while logged out.
- Output goes to the journal → `journalctl --user -u <unit>`.

`~/.config/systemd/user/health.service`:
```ini
[Unit]
Description=Health snapshot of this server

[Service]
Type=oneshot
ExecStart=%h/bin/health.sh
```

`~/.config/systemd/user/health.timer`:
```ini
[Unit]
Description=Run health snapshot every 15 minutes

[Timer]
OnCalendar=*:0/15
Persistent=true

[Install]
WantedBy=timers.target
```

```bash
systemctl --user daemon-reload
systemctl --user start health.service
systemctl --user status health.service
journalctl --user -u health.service -n 40 --no-pager
systemctl --user enable --now health.timer
systemctl --user list-timers
systemd-analyze calendar '*:0/15'
systemd-analyze calendar 'Mon..Fri 09:00'
```

`Type=oneshot` = run once and exit. `%h` = home dir.

## Challenge
Answer in my own words:
1. `daemon-reload` vs `restart` — what does each actually do?
2. What does `Persistent=true` do if the machine was off when the timer should have fired?
3. Two things in `health.sh` that behave differently or fail under systemd vs my terminal (hint: `journalctl -u ssh` — which user runs it, what can that user read?).
4. Two reasons a systemd timer beats cron.

Paste back: `systemctl --user list-timers` output + answers.

## What I actually did today (session log)
- Asked Claude Code (on the server) to audit the machine. It inventoried hardware, services, ports, Docker, Tailscale, cron/timers, SSH config and logs (findings in §1).
- Agreed on the 8-phase roadmap (§2).
- Started Phase 1 (backups): learned what to back up and why (§3). Decided to first make a one-time raw copy to my Samsung T7 Shield 2 TB. The T7 is plugged into the **Mac**, not the server (`lsblk` on Ubuntu didn't show it), so the copy is a pull over SSH from the Mac.
- Paused the backup ("will do later") and chose to focus on learning lessons instead of fixing audit findings.
- Got Lesson 1: systemd service + timer for `health.sh` (§4). Not done yet.
- Asked for a skill that saves each session's summary + notes into this vault.

## Q&A — what I asked and how it was solved

**Q1. Can you audit this machine and tell me how far I can push it to learn DevOps for my first job?**
- See §1 and §2. Short answer: far enough for a junior role (Linux, Bash, systemd, Docker, Ansible, Terraform, CI/CD, monitoring, k3s). Only cloud needs an external account (AWS free tier).

**Q2. I have a 2 TB Samsung T7 Shield — how do I copy the raw data to it up to today?**
- Don't copy the raw `postgres/` folder (live DB → inconsistent copy). Take a `pg_dumpall` dump instead, then rsync `library/immich/` + dump + `docker-compose.yml` + `.env`.
- On exFAT use `rsync -rt` (not `-a`). Verify with a checksum dry run (`rsync -rtc --dry-run --itemize-changes`). Unmount/eject before unplugging.

**Q3. I'm connected to the machine from the Mac over SSH (T7 is on the Mac).**
- Use two terminals: SSH session for the DB dump on Ubuntu, a plain Mac terminal to `rsync host:path` the data onto `/Volumes/<T7>`. That's a pull backup.
- macOS rsync is old → `--progress` instead of `--info=progress2`. Interrupted? Re-run the same command; rsync resumes.

## Key lessons
- Inventory first: OS, hardware, ports (`ss -tulpn`), services, timers, containers, exposure (Funnel!), pending updates, logs.
- Every listening port and every public route must be explainable.
- Back up **dumps**, not live database files. Skip what can be regenerated.
- A backup you haven't restored is not a backup. Mirror (rsync) ≠ versioned backup (restic).
- Pull backups keep backup credentials off the server.
- systemd: `.service` = what, `.timer` = when; user units + linger = no sudo, runs while logged out.

## Still to fill in
- `systemctl --user list-timers` output:
- Challenge answers 1–4:
- DB dump size / `CREATE TABLE` count:
- T7 copy: file counts match? checksum dry run empty?

Day 01 leftovers from the audit: 4 threads (`nproc`), 8.2 GiB available RAM, load average 0.76 (the 9.91 from Day 01 was gone; likely boot-time apt/snap/Immich ML work).

## Carry over to Day 03
- [ ] Finish Lesson 1: health.service + health.timer, answer the challenge
- [ ] Phase 1: DB dump + one-time copy to the T7 + verify
- [ ] Phase 1: restic repo, backup script, systemd timer, retention, **restore test**
- [ ] Decide on Funnel (reset or switch to `tailscale serve`)
- [ ] DHCP reservation for 192.168.0.215 (from Day 01)

## Next — Day 03
Lesson 2: rewrite `health.sh` as defensive Bash (`set -euo pipefail`, thresholds, exit codes, ntfy alert), run it from the timer.
