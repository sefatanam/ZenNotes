How to `git bisect` a frontend regression in a separate worktree when the app needs local config that must never be committed. A worktree-only `post-checkout` hook sets the config after every step, and Node is pinned on the command line instead of in `package.json`. That way you can mark commits in lazygit and test in the browser without fixing anything by hand. Written while hunting the ONE-2419 "Move to folder" bug in `universal`. Version 2: version 1 (a patch-based hook) broke in practice, see "What went wrong with v1".

## Situation

- **Bug:** the "Move to folder" tile action no longer works in search results.
- **First idea:** bisect from where `layout-linked-document-display.component.html` was introduced.
- **Why that doesn't help:** the file was created in `3a1aadd8c` on **2020-01-28** ("search module start"). That is thousands of commits back and not a useful bisect boundary. A file's creation date says nothing about when a bug arrived.

Recent commits on that template:

| Commit | Date | Ticket | What changed | Suspect? |
| --- | --- | --- | --- | --- |
| `d279f92ae` | 2026-11-19 | ONE-2260 | `searchHighlight` pipe gets a `searchText` argument | Unlikely (display only) |
| `867b712af` | 2025-11-14 | ONE-1700 | Removes the `[isToOpenDocView]` binding and `@Input`, reworks `action-renderer`, `uc-tile-click-view.directive`, `view-document.service` | **Main suspect** (tile actions) |
| `bc9df570d` | 2025-08-21 | ONE-1609 | Search highlight in tiles | Unlikely |

### Range actually bisected

| Mark | Commit | Version |
| --- | --- | --- |
| good | `244984416` ONE-1071 | `OneClient_1.0.56` |
| bad | `d6f173eb5` | develop tip (1.0.67+88) |
| bad | `cf48c91f6` ONE-1783 | 1.0.63+39 (between .63 and .64) |

About 339 commits, so about 8–9 steps. ONE-1700 (`867b712af`) is inside the range, and it first shipped in `OneClient_1.0.64`.

**Shortcut:** test `867b712af^` and `867b712af`. If the first works and the second fails, ONE-1700 is the cause and you're done.

## Problem

Running the client locally needs two things that must **never be committed**:

| What | Where | Why it's needed |
| --- | --- | --- |
| Dev server URLs | `ClientApp/src/assets/appconfig.json`: `apiBaseUrl`, `proxyBaseUrl`, `useSameDomainForProxyUrl` | Point the client at the ecmdev01 backend |
| Node 16 | `ClientApp/package.json`: `"volta": {"node": "16.20.2"}` | The old Angular build doesn't run on the default Node 24 |

Both must be in place after **every** checkout that bisect does. lazygit runs the checkouts, so you can't wrap `git bisect good/bad` in your own script.

## Strategy (v2, works)

1. **A dedicated worktree** (`bisect-2419`). The bisect never touches your main checkout.
2. **Node is pinned on the command line, not in `package.json`.** `volta run --node 16.20.2 npm start`. `package.json` changes in many commits of the range, and any local edit to it blocks those checkouts.
3. **The config keys are set by the hook, not patched in.** A small `local-config.json` holds just the keys. After every HEAD move, the `post-checkout` hook loads whatever `appconfig.json` the commit has, overwrites those keys and writes the file back. There's nothing to merge, so it never conflicts and it works on any version of the file.
4. **The hook runs only in this worktree.** `extensions.worktreeConfig = true`, then `git config --worktree core.hooksPath <dir>`. Hooks in the shared `.git/hooks` would run in every worktree.

Everything lives in the worktree's private git dir, `$(git rev-parse --absolute-git-dir)` (here `universal/.git/worktrees/bisect-2419`). Git never commits anything there, and `git worktree remove` deletes it.

> `~` is your **home folder** (`/Users/anam`), not the system root `/`. The worktree git dir avoids putting files in either.

## One-time setup

```sh
cd /Users/anam/Documents/repos/work/universal__worktrees/bisect-2419
GITDIR=$(git rev-parse --absolute-git-dir)
mkdir -p "$GITDIR/bisect-hooks"

git config extensions.worktreeConfig true
git config --worktree core.hooksPath "$GITDIR/bisect-hooks"
```

### `$GITDIR/local-config.json`: only the keys to change

```json
{
  "proxyBaseUrl": "https://ecmdev01-hb-t.allgeier-it.de/proxy",
  "apiBaseUrl": "https://ecmdev01-hb-t.allgeier-it.de/integrator",
  "useSameDomainForProxyUrl": false
}
```

### `$GITDIR/bisect-hooks/post-checkout`

```sh
#!/bin/sh
# post-checkout args: $1 = previous HEAD, $2 = new HEAD, $3 = 1 for a branch checkout, 0 for a file checkout
# Sets local-only keys in appconfig.json after every HEAD move (bisect steps).
# It writes the keys directly instead of patching, so the result never conflicts, whatever the file's version.

[ "$3" = "1" ] || exit 0

GITDIR="$(git rev-parse --absolute-git-dir)"
OVERRIDES="$GITDIR/local-config.json"
TARGET="1. Universal.Client/metasonic.Universal.Client/ClientApp/src/assets/appconfig.json"

python3 - "$TARGET" "$OVERRIDES" <<'EOF'
import json, sys
target, overrides = sys.argv[1], sys.argv[2]
with open(target) as f: cfg = json.load(f)
with open(overrides) as f: cfg.update(json.load(f))
with open(target, "w") as f:
    json.dump(cfg, f, indent=2); f.write("\n")
EOF
[ $? -eq 0 ] && echo "[bisect] appconfig.json overrides set" || echo "[bisect] !! could not set appconfig.json"

if ! git diff --quiet "$1" "$2" -- "*package.json" "*package-lock.json"; then
  echo "[bisect] !! package.json changed: stop ng serve, npm install, restart"
fi
```

```sh
chmod +x "$GITDIR/bisect-hooks/post-checkout"
```

To add another key later, put it in `local-config.json`. The hook doesn't change.

## Per-step loop

1. **lazygit:** mark the current commit good/bad (`b`). Git checks out the next one, and the hook prints `[bisect] appconfig.json overrides set`.
2. **Check that HEAD really moved.** lazygit's "← current" is the commit bisect *wants*, not the one you're on:
   ```sh
   git rev-parse --short HEAD
   cat "$(git rev-parse --absolute-git-dir)/BISECT_EXPECTED_REV"   # must match
   ```
3. If the hook printed `package.json changed`, stop the dev server and run `volta run --node 16.20.2 npm install` in `ClientApp`.
4. Run or keep running `volta run --node 16.20.2 npm start`. It rebuilds by itself when files change.
5. Hard-reload the browser and test "Move to folder". Repeat until git prints `<sha> is the first bad commit`.

If a commit doesn't build for unrelated reasons, mark it **skip**. Don't guess.

## What went wrong with v1 (and the fix)

| # | What happened | Why | Fix |
| --- | --- | --- | --- |
| 1 | lazygit showed `95512083 ← current`, but HEAD stayed on develop. Testing then would have tested develop | Local edits to `package.json` and `appconfig.json`, and both files differ at the target commit, so git **refused** the checkout. lazygit still shows the bisect's expected commit as "current" | Discard the edits, then `git checkout $(cat $GITDIR/BISECT_EXPECTED_REV)`. Always compare HEAD with `BISECT_EXPECTED_REV` after a mark |
| 2 | Patching `package.json` (the volta pin) | `package.json` changes in a lot of commits of the range, so it keeps blocking checkouts | Don't touch `package.json`. Use `volta run --node 16.20.2 …` |
| 3 | `git apply --3way` of the `appconfig.json` patch → `[bisect] !! config conflict`, file left `UU` | The URL lines differ between versions (`/proxy`, `http://yourURL:90/proxy`, …), so the 3-way merge conflicts. A conflict in the index **blocks every further checkout** (`you need to resolve your current index first`) | Replace the patch with the "set keys" hook above. To get out of a conflict: `git checkout HEAD -- "<appconfig.json path>"` |
| 4 | The bisect was suddenly gone (`We are not bisecting`) | A `git bisect reset` happened (in lazygit). The reflog shows `checkout: moving from bisect-2419 to bisect-2419` | Start again with the same marks. `git bisect log` before a reset is a good habit, since you can replay it with `git bisect replay <file>` |

Restarting with the same marks:

```sh
git bisect start
git bisect bad d6f173eb5
git bisect good 244984416
git bisect bad cf48c91f6
```

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| HEAD ≠ `BISECT_EXPECTED_REV` after a mark | Checkout refused (local changes would be overwritten) | `git checkout -- "<appconfig.json path>"`, then `git checkout $(cat $GITDIR/BISECT_EXPECTED_REV)`. The hook sets the keys again |
| `you need to resolve your current index first` | A file is in conflict (`UU` in `git status`) | `git checkout HEAD -- <file>` |
| `[bisect] !! could not set appconfig.json` | The JSON at that commit doesn't parse, or the path changed | Look at the file. Edit by hand for this step |
| `[bisect] !! package.json changed` | Dependencies differ between commits | `volta run --node 16.20.2 npm install`, restart the dev server |
| An untracked `src/app/services/generated/` folder | Created by the build | Harmless. It only blocks a checkout if a commit starts tracking those files; then delete it |
| App looks like the wrong version | Browser or Angular cache, or HEAD didn't move | Check HEAD first, then hard-reload or restart the dev server |
| Hook never runs | `core.hooksPath` not set, or the file isn't executable | `git config --worktree --get core.hooksPath`; `chmod +x` |

## Options I ruled out

| Option | Why not |
| --- | --- |
| Editing the config by hand each step | Slow, easy to forget, and a forgotten step gives you a wrong good/bad mark |
| `git apply --3way` patch in the hook (v1) | Conflicts whenever the edited lines differ across versions, and the conflict blocks the next checkout |
| Local `package.json` edit for the Node version | Blocks every checkout where `package.json` changed |
| Wrapper script around `git bisect good/bad` | lazygit runs the checkout itself |
| `git update-index --skip-worktree` | Checkout **fails** as soon as a commit changes the file |
| Hook in the shared `.git/hooks` | Would run in every worktree |

## Cleanup

```sh
git bisect reset
git config --worktree --unset core.hooksPath
git worktree remove bisect-2419     # also deletes the hook + local-config.json
```

`extensions.worktreeConfig` can stay `true`. It's harmless.

## How it works

- Git keeps **local edits across a checkout** when the target commit doesn't change that file. It refuses the checkout when the commit *does* change it. So the fewer tracked files you edit, the fewer refused steps: here only `appconfig.json` is edited.
- `post-checkout` gets `$1` (old HEAD), `$2` (new HEAD) and `$3` (1 = HEAD moved). `git checkout -- file` passes `$3 = 0`, so discarding the edit doesn't immediately put it back.
- Setting keys (load → update → dump) is idempotent and doesn't depend on the version. The result is the same however many times it runs, and it doesn't care what the other lines look like. Patching depends on the surrounding lines staying the same.
- lazygit marks `BISECT_EXPECTED_REV` as "current". Only `HEAD` tells you what's really checked out.
