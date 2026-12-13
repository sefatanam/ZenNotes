---
date: 2026-12-13
day: 1
topic: SSH keys, server recon, processes, systemd & journald, SSH hardening
tags: [homelab, linux, devops, ubuntu]
status: done
---

# Day 01 — Know your server like an on-call engineer

**Machine:** Ubuntu server (headless), i5 4th gen, 12 GB RAM
**Goal:** Key-based SSH, 2-minute health check, read real logs, harden SSH.

## 1. SSH keys (on laptop)

```bash
ssh-keygen -t ed25519 -C "sefat-laptop"
ssh-copy-id youruser@192.168.x.x
```

`~/.ssh/config`:
```
Host homelab
    HostName 192.168.x.x
    User youruser
    IdentityFile ~/.ssh/id_ed25519
```
→ `ssh homelab`

> Why: real infra never uses passwords. `~/.ssh/config` is how you manage many hosts.

## 2. Recon — what machine am I on?

| Command | What it tells you |
| --- | --- |
| `hostnamectl` | OS, kernel, hostname |
| `uptime` | uptime + load average (1/5/15 min) |
| `nproc` / `lscpu` | CPU threads / details |
| `free -h` | RAM — read **available**, not free |
| `df -h` / `lsblk` | disk usage / disks & partitions |
| `ip -br a` / `ip route` | interfaces / default gateway |
| `sudo ss -tulpn` | listening ports + owning process |

**Concepts**
- Load average ≈ processes waiting for CPU. Compare to `nproc`: load = nproc → CPU saturated.
- Linux uses spare RAM as disk cache → "free" looks low; "available" is the truth.
- Every listening port = attack surface. Be able to explain each one.

## 3. Processes

```bash
ps aux --sort=-%mem | head -6
ps aux --sort=-%cpu | head -6
htop          # t = tree view, F6 = sort
```
Everything descends from **PID 1 = systemd**.

## 4. systemd & logs

```bash
systemctl list-units --type=service --state=running
systemctl status ssh
systemctl --failed
journalctl -u ssh --since "1 hour ago"
journalctl -p err -b      # errors this boot
journalctl -f             # live tail
```
Experiment: `journalctl -u ssh -f` in one terminal, failed login `ssh wronguser@homelab` from laptop → watch it appear.

## 5. SSH hardening + the gotcha

⚠️ Keep an existing session open while changing SSH.

**Gotcha:** sshd uses the **first** value it sees; `sshd_config.d/*.conf` read alphabetically. Ubuntu's `50-cloud-init.conf` may set `PasswordAuthentication yes` → a `99-*.conf` loses silently. Use `00-hardening.conf`.

`/etc/ssh/sshd_config.d/00-hardening.conf`:
```
PasswordAuthentication no
PermitRootLogin no
KbdInteractiveAuthentication no
```
```bash
sudo sshd -t                                        # validate
sudo sshd -T | grep -Ei 'passwordauth|permitroot'   # EFFECTIVE config
sudo systemctl restart ssh
ssh -o PubkeyAuthentication=no ubuntu              # should be refused
```
> Lesson: verify the *effective* config, not the file you edited.

## Challenge — `~/bin/health.sh`
Print: hostname + uptime, RAM used/total, root disk %, top 3 processes by memory, failed SSH logins today
(hint: `journalctl -u ssh --since today | grep -cE "Failed|Invalid"`).

## What I actually did today (session log)

**My setup**
- Server: Ubuntu, hostname `anam`, user `apple`, IP `192.168.0.215`
- Mac `~/.ssh/config` alias is `ubuntu` (not `homelab`):
```
Host ubuntu
    HostName 192.168.0.215
    User apple
    IdentityFile ~/.ssh/id_ed25519
    UseKeychain yes
```
- Find my Mac's own IP: `ipconfig getifaddr en0`. Find the server's IP: `ip -br a` on the server, or the router's DHCP client list. TODO: set a DHCP reservation so the IP never changes.

**1. Read `uptime`**
- Output: `11:07:21 up 1:23, 2 users, load average: 9.91, 7.99, 4.83`
- = current time, up 1h23m since boot, 2 logged-in sessions, load over the last 1/5/15 min.
- Load = processes running or waiting (incl. waiting on disk). Compare with `nproc`: 9.91 on ~4 threads ≈ 2.5× overloaded, and rising (15m → 1m). **Not investigated yet**, next step: `top` (us/sy = CPU-bound, wa = disk I/O), `ps -eo state,pid,cmd | grep "^D"`, and check `apt`/`unattended-upgrades`/`snapd`.

**2. Hardened SSH, then locked myself out**
- Created `/etc/ssh/sshd_config.d/00-hardening.conf` with `PasswordAuthentication no`, `PermitRootLogin no`, `KbdInteractiveAuthentication no`, then `sudo systemctl restart ssh`.
- New login: `ssh ubuntu` → `apple@192.168.0.215: Permission denied (publickey).`
- The config was correct. The problem: with passwords off, a key was the only way in, and the server didn't accept my key.

**3. Found the root cause**
- An old SSH session was still open (a restart doesn't kill existing sessions; 🌐 in my starship prompt = I'm inside SSH). That was my lifeline, so no monitor needed.
- `~/.ssh/authorized_keys` **didn't exist** on the server. `ssh-copy-id` had never run, so I'd been logging in with my password the whole time without noticing.

**4. Fixed it by hand**
- On the Mac: `cat ~/.ssh/id_ed25519.pub`, a single line: `ssh-ed25519 <base64 key> <comment>`
- On the server: `nano ~/.ssh/authorized_keys`, typed the key on one line (case-sensitive; watch for 0/O and l/1/I).
- Permissions: `chmod 700 ~/.ssh` and `chmod 600 ~/.ssh/authorized_keys` (sshd ignores keys with loose permissions).
- Checked my typing: `ssh-keygen -lf ~/.ssh/id_ed25519.pub` (Mac) vs `ssh-keygen -lf ~/.ssh/authorized_keys` (server). The fingerprints must match.
- ✅ `ssh ubuntu` now logs in with no password, and password auth is disabled.
- Final check: `ssh -o PubkeyAuthentication=no ubuntu` should be **refused**.

## Q&A — what I asked and how it was solved

**Q1. How do I find the host IP on my Mac?**
- Mac's own IP: `ipconfig getifaddr en0` (Wi-Fi; try `en1` if empty).
- Server's IP (for `HostName` in `~/.ssh/config`): `ip -br a` on the server, or `arp -a` / the router's DHCP client list from the Mac.
- Tip: set a DHCP reservation on the router so the server IP never changes.

**Q2. How do I read `uptime` output — `11:07:21 up 1:23, 2 users, load average: 9.91, 7.99, 4.83`?**
- Current time · up 1h23m since boot · 2 logged-in sessions · load avg over the last 1 / 5 / 15 min.
- Load = processes running or waiting (CPU *or* disk I/O). Always compare with `nproc`: below = fine, equal = busy, above = queuing.
- 9.91 on ~4 threads ≈ 2.5× overloaded, and rising → something started recently.
- Diagnose: `top` (P sorts by CPU; `us/sy` high = CPU-bound, `wa` high = disk), `ps -eo state,pid,cmd | grep "^D"`, `ps aux | grep -E "apt|dpkg|unattended"`.

**Q3. After adding the 3 hardening rules and restarting ssh, `ssh ubuntu` gives `Permission denied (publickey)`. Why?**
- The rules were correct. Turning off passwords left key auth as the only way in, and the server rejected my key → no way left.
- Debug steps: check `User` in `~/.ssh/config` matches the server user, `ssh -v ubuntu` to see which key is offered, `sudo journalctl -u ssh -n 30` on the server for the real reason.
- Recovery options: an already-open SSH session (restarts don't kill it), or a physical console → temporarily `PasswordAuthentication yes`, fix the key, re-harden.

**Q4. My config files look right (screenshots) — so why can't I connect?**
- The screenshot was taken *inside* an SSH session on the server (🌐 in the starship prompt = SSH, `anam` = server hostname) → that session was my lifeline.
- `User apple` was correct, so the issue had to be the key on the server side.

**Q5. There's no `authorized_keys` in `~/.ssh` on Ubuntu.**
- That's the root cause: `ssh-copy-id` never ran, so I'd been using password login all along without noticing.
- Fix: put the Mac's public key into the server's `~/.ssh/authorized_keys`, `chmod 700 ~/.ssh`, `chmod 600 ~/.ssh/authorized_keys`, test with `ssh ubuntu` from a new terminal.

**Q6. How do I create `authorized_keys` by typing it by hand (no copy-paste)?**
- Mac: `cat ~/.ssh/id_ed25519.pub` → one line: `ssh-ed25519 <base64 key> <optional comment>`.
- Server: `nano ~/.ssh/authorized_keys`, type it on ONE line (case-sensitive; watch 0/O and l/1/I), Ctrl+O, Enter, Ctrl+X.
- Verify the typing: `ssh-keygen -lf ~/.ssh/id_ed25519.pub` (Mac) and `ssh-keygen -lf ~/.ssh/authorized_keys` (server) → fingerprints must match.

**Q7. So I just copy the public key into `authorized_keys`, that's it?**
- Yes. Only the `.pub` file. The private key (`id_ed25519`) never leaves the Mac.
- Private key = proof of identity; public key on the server = how it checks that proof. Another device = add its `.pub` as a new line.

**Q8. What's the difference between `chmod 700` and `600`?**
- Digits = owner / group / others; r=4, w=2, x=1 → 7 = rwx, 6 = rw-.
- `700` = `rwx------`, `600` = `rw-------`. Both = only me.
- x on a directory = can enter it → `~/.ssh` needs 700. x on a file = can run it → `authorized_keys` is plain text → 600. Scripts get x (`chmod +x health.sh`).

## Key lessons
- **Never close your working session** until a NEW session has logged in with the key. Test key login *before* disabling passwords.
- `authorized_keys` = the list of **public** keys (`.pub`) this server trusts, one per line. The private key (`id_ed25519`) never leaves the Mac.
- Private key proves who I am; the public key on the server checks that proof.
- sshd reads `sshd_config.d/*.conf` alphabetically and the **first** value wins, so name files `00-…`. Check the effective config with `sudo sshd -T`.
- chmod digits = owner/group/others; r=4, w=2, x=1. `700` = `rwx------` (directories need x to be entered), `600` = `rw-------` (plain files). Scripts get x: `chmod +x health.sh`.
- `journalctl -u ssh -n 30` tells you *why* a login was refused.

## Still to fill in
- Threads (`nproc`):
- RAM available (`free -h`):
- Listening ports (`sudo ss -tulpn`):

## Carry over to Day 02
- [ ] Investigate the high load average (9.91)
- [ ] Write the `~/bin/health.sh` challenge script
- [ ] DHCP reservation for 192.168.0.215 on the router

## Next — Day 02
Users, groups, permissions, Linux filesystem layout (`/etc`, `/var`, `/opt`), `chmod`/`chown`, sudoers.
