How to `git bisect` a frontend regression in a separate worktree when the app needs local JSON config edits that must never be committed. A worktree-only `post-checkout` hook re-applies the config after every step, so you can mark commits in lazygit and test in the browser without fixing config by hand. Written while hunting the ONE-2419 "Move to folder" bug in `universal`.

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

### Range to bisect

| Mark | Version | Why |
| --- | --- | --- |
| good | `OneClient_1.0.63` | Last release before ONE-1700. If it's already broken there, fall back to `OneClient_1.0.62` |
| bad | `develop` (or `OneClient_1.0.67.2`) | Bug is present |

ONE-1700 first shipped in `OneClient_1.0.64`.

**Shortcut before a full bisect:** test `OneClient_1.0.63` and `OneClient_1.0.64`. If the button works in .63 and is broken in .64, test `867b712af^` and `867b712af`. If the first works and the second fails, ONE-1700 is the cause and you're done.

## Problem

Running the client locally needs edits to tracked files: `config.json` and the `package.json` next to it. Those edits:

1. must **never be committed**, and
2. must be in place after **every** checkout that bisect does, or the app can't run.

Doing this by hand at each of ~10 bisect steps is slow and easy to get wrong. And lazygit runs the checkouts, so you can't wrap `git bisect good/bad` in your own script.

## Strategy

Three pieces:

1. **A dedicated worktree** (`bisect-2419`). The bisect never touches your main checkout, and you can keep working there.
2. **The config edits saved as a patch.** A patch merges into whichever version of the file a commit has (`git apply --3way`). Copying a whole file would overwrite structure changes from other versions.
3. **A `post-checkout` hook that only this worktree uses.** Git runs it after every checkout, including the ones bisect does from lazygit, and it applies the patch.

Hooks normally live in the shared `.git/hooks`, so every worktree would run them. To limit a hook to one worktree:

- `extensions.worktreeConfig = true` lets each worktree have its own config (`config.worktree`).
- `git config --worktree core.hooksPath <dir>` then points **only this worktree** at its own hooks folder.

The hook and patch go in the worktree's private git dir, `$(git rev-parse --absolute-git-dir)` (e.g. `universal/.git/worktrees/bisect-2419`). Git never commits anything there, and `git worktree remove` deletes it. Nothing is left in `$HOME` or the repo.

> Side note: `~` means your **home folder** (`/Users/anam`), not the system root `/`. `mkdir -p ~/x` creates `/Users/anam/x`. Using the worktree git dir avoids even that.

## One-time setup

Run these inside the worktree, **while the config files are edited the way you need them**:

```sh
cd /path/to/bisect-2419

GITDIR=$(git rev-parse --absolute-git-dir)      # .../.git/worktrees/bisect-2419
mkdir -p "$GITDIR/bisect-hooks"

# 1. Save ALL local-only edits as one patch (config.json AND package.json)
git diff -- "path/to/config.json" "path/to/package.json" > "$GITDIR/config.patch"
#    quote paths, the repo has "1. Universal.Client/..."

# 2. Hooks for this worktree only
git config extensions.worktreeConfig true
git config --worktree core.hooksPath "$GITDIR/bisect-hooks"
```

Check that the patch contains every file: `grep '^diff --git' "$GITDIR/config.patch"` should list both `config.json` and `package.json`.

### Adding another local-only file later

The hook doesn't care which files are in the patch, so you don't need to touch the hook or its settings. Only the patch has to be made again. This happened here: the setup first covered only `config.json`, and then `package.json` also needed a local edit.

```sh
cd /path/to/bisect-2419
GITDIR=$(git rev-parse --absolute-git-dir)

# 1. config.json is already applied by the hook. Now make the package.json edit by hand.
# 2. Make the patch again from BOTH files (this replaces the old one)
git diff -- "path/to/config.json" "path/to/package.json" > "$GITDIR/config.patch"
# 3. Check
grep '^diff --git' "$GITDIR/config.patch"
```

This works in the middle of a bisect too. Re-run `npm install` if the `package.json` edit affects dependencies.

### The hook: `$GITDIR/bisect-hooks/post-checkout`

```sh
#!/bin/sh
# post-checkout args: $1 = previous HEAD, $2 = new HEAD, $3 = 1 for a branch checkout, 0 for a file checkout
PATCH="$(git rev-parse --absolute-git-dir)/config.patch"

# Only react to HEAD moves, not `git checkout -- file`
[ "$3" = "1" ] || exit 0

# Idempotent: if the patch reverses cleanly, it's already applied
if git apply --reverse --check "$PATCH" 2>/dev/null; then
  echo "[bisect] config already applied"
elif git apply --3way "$PATCH"; then
  echo "[bisect] config applied"
else
  echo "[bisect] !! config conflict, fix by hand"
fi

# ng serve won't notice dependency changes
if ! git diff --quiet "$1" "$2" -- "*package.json" "*package-lock.json"; then
  echo "[bisect] !! package.json changed: stop ng serve, npm install, restart"
fi
```

```sh
chmod +x "$GITDIR/bisect-hooks/post-checkout"
```

**Test the hook before bisecting:** run `git checkout HEAD~1` (then `git checkout -` to go back) and confirm `[bisect] config ...` is printed. In lazygit, the hook's output shows in the command log.

## Per-step loop

1. **Terminal 1:** `ng serve` in the worktree's `ClientApp`. Leave it running; it rebuilds when the files change.
2. **lazygit:** start the bisect (`b` on the bad commit, then mark the good one). After that, `b` marks the current commit good or bad.
3. Git checks out the next commit, and the hook puts the config back.
4. Wait for `ng serve` to finish rebuilding, reload the browser (a hard reload is safest) and test "Move to folder".
5. Mark it in lazygit. Repeat until git prints `<sha> is the first bad commit`.

Equivalent CLI start, for reference:

```sh
git bisect start
git bisect bad develop
git bisect good OneClient_1.0.63
```

If one commit doesn't build for unrelated reasons, mark it **skip**. Don't guess good or bad.

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| `Your local changes ... would be overwritten by checkout` | The next commit changes one of your patched files (`config.json` or `package.json`), so git won't carry your edit over | `git checkout -- "path/to/config.json" "path/to/package.json"`, mark the commit again; the hook re-applies the patch. Because of the `$3` check, this file-level checkout doesn't re-trigger the hook |
| `package.json` conflict after a step | The commit changed dependencies next to your local edit | Fix the markers (keep both changes), `npm install`, restart `ng serve` |
| `[bisect] !! config conflict` | The config changed a lot at this commit | Fix the conflict markers in the JSON by hand. If it keeps happening, regenerate the patch from this version |
| `[bisect] !! package.json changed` | Dependencies differ between commits | Stop `ng serve`, `npm install`, restart |
| App behaves as if it's an older version | Browser or Angular cache | Hard reload. Restart `ng serve` if needed |
| Hook never runs | `core.hooksPath` not set for the worktree, or the file isn't executable | `git config --worktree --get core.hooksPath`; `chmod +x` |

## Options I ruled out

| Option | Why not |
| --- | --- |
| Editing the config by hand each step | Slow, easy to forget, and a forgotten step gives you a wrong good/bad mark |
| Wrapper script around `git bisect good/bad` | Works on the CLI, but lazygit runs the checkout itself |
| `git update-index --skip-worktree` | Checkout **fails** as soon as a commit changes the file, which is the exact case you have to handle |
| Copying whole config files back in | Overwrites structure changes from other versions; a patch merges instead |
| Hook in the shared `.git/hooks` | Would run in every worktree, including the main one |

## Cleanup

```sh
git bisect reset                                  # back to where you started
git config --worktree --unset core.hooksPath      # stop the hook
# when completely done:
git worktree remove bisect-2419                   # also deletes the hook + patch in the worktree git dir
```

`extensions.worktreeConfig` can stay `true`. It's harmless.

## How it works

- Git keeps **local edits across a checkout** when the target commit doesn't change that file. So most bisect steps don't touch your config, and the hook just says "already applied". The hook only matters when a commit does change the file.
- `post-checkout` gets `$1` (old HEAD), `$2` (new HEAD) and `$3` (branch checkout flag). Bisect steps are HEAD moves (`$3 = 1`), so file-level `git checkout -- file` doesn't trigger the patch.
- `git apply --reverse --check` succeeds only if the patch is already applied. That makes the hook idempotent, so running it twice never applies the patch twice.
- `--3way` uses the blob ids in the patch to do a real merge. If the merge fails, git leaves conflict markers instead of silently writing a broken config.
