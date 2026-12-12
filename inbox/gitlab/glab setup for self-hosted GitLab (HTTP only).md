How to set up the `glab` CLI against a self-hosted GitLab that serves its API over **HTTP only** (no 443), with SSH for git. Written after fixing a `connection refused` error on `dev-s-gitlab-01.ad.local`.

## Symptom

```
* metasonic/one/universal: Get "https://dev-s-gitlab-01.ad.local/api/v4/projects/...": dial tcp 10.100.207.8:443: connect: connection refused
```

`connection refused` means glab never reached the server. Your token and SSH key aren't the cause: the request failed before authentication.

## Diagnose

| Check | Command | Meaning |
| --- | --- | --- |
| DNS resolves | `dscacheutil -q host -a name dev-s-gitlab-01.ad.local` | Gives an IP: the VPN or network is fine |
| Which ports are open | `nc -vz -G 3 dev-s-gitlab-01.ad.local 443` (also 80, 22) | 443 refused + 80 open means the server is HTTP only |
| API answers on HTTP | `curl -s -o /dev/null -w '%{http_code}\n' http://dev-s-gitlab-01.ad.local/api/v4/version` | `401` means the API is there (it just wants a login) |
| glab config | `~/Library/Application Support/glab-cli/config.yml` (macOS) | Look at the `hosts:` block for the server |

## Root cause

The first `glab auth login` was given the **SSH address** as the hostname, so the host block was saved as:

```yaml
DEV-S-GitLab-01.ad.local:
    api_host: git@DEV-S-GitLab-01.ad.local    # wrong: no git@
    ssh_host: git@DEV-S-GitLab-01.ad.local
    api_protocol: http
```

- glab looks up the **lowercase** hostname from the remote, so the mixed-case key never matched and glab fell back to `https`.
- `api_host: git@…` isn't a valid hostname anyway.

## Fix

1. Back up and log out of the broken entry:
   ```sh
   cp ~/Library/Application\ Support/glab-cli/config.yml{,.bak}
   glab auth logout --hostname DEV-S-GitLab-01.ad.local
   ```
2. If the host block is still in `config.yml`, delete it by hand.
3. Log in again with a **lowercase hostname and no `git@`**:
   ```sh
   glab auth login --hostname dev-s-gitlab-01.ad.local --api-protocol http --git-protocol ssh
   ```
4. Set the default host:
   ```sh
   glab config set host dev-s-gitlab-01.ad.local --global
   ```

### Logging in from a non-interactive shell (e.g. `!` in Claude Code)

The login can't prompt there, so pipe the token in from the clipboard:

```sh
pbpaste | glab auth login --hostname dev-s-gitlab-01.ad.local --api-protocol http --git-protocol ssh --stdin
```

> Copy the token **last**. Copying the command afterwards replaces the token on the clipboard, glab stores the command text as the token, and you get `401 Unauthorized`. A personal access token starts with `glpat-` and needs the `api` scope.

## Verify

```sh
glab auth status --hostname dev-s-gitlab-01.ad.local
glab mr list
```

Expected: `Logged in to dev-s-gitlab-01.ad.local as <user> (keyring)`, with `API calls ... made over http protocol`.

## Notes

- `git@host:group/repo.git` is the **git remote** format only. Never type it as a glab hostname.
- Over HTTP the token travels unencrypted on the internal network. That comes from how the server is set up, not from glab.
- After a successful login, copy something else to the clipboard so the token isn't left there.
