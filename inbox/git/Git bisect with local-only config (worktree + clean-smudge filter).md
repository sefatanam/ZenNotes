How to `git bisect` a frontend regression in a separate worktree when the app needs local edits to **tracked** files (`appconfig.json` URLs, the Node pin in `package.json`) that must never be committed, and must survive every bisect step **without git ever refusing a checkout**. The answer is a git **clean/smudge filter** that only this worktree uses. Git writes your values into the files on checkout, but always sees the files as unchanged. You mark commits in lazygit, and nothing else is needed. Written while hunting the ONE-2419 "Move to folder" bug in `universal`.

This is version 3. Versions 1 (patch in a `post-checkout` hook) and 2 (hook that sets keys) broke in real use. Both are kept below under "History", because the reasons they broke are the useful part.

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

### Range

| Mark | Commit | Version |
| --- | --- | --- |
| good | `244984416` ONE-1071 | `OneClient_1.0.56` |
| bad | `d6f173eb5` | develop tip (1.0.67+88) |
| bad | `cf48c91f6` ONE-1783 | 1.0.63+39 (between .63 and .64) |

About 339 commits between the good one and `cf48c91f6`, so about 8–9 steps. ONE-1700 (`867b712af`) is inside the range, and it first shipped in `OneClient_1.0.64`.

**Shortcut:** test `867b712af^` and `867b712af`. If the first works and the second fails, ONE-1700 is the cause.

## Problem

| Local-only change | File | Why |
| --- | --- | --- |
| `apiBaseUrl`, `proxyBaseUrl` → ecmdev01, `useSameDomainForProxyUrl: false` | `ClientApp/src/assets/appconfig.json` | Point the client at the dev backend |
| `"volta": {"node": "16.20.2"}` | `ClientApp/package.json` | The Angular 11 build needs Node 16, and Volta reads the pin from `package.json` |

Requirements:

1. Never committed.
2. Present after **every** bisect step.
3. **Never block a checkout.** Git refuses `checkout` when a file has local changes and the target commit changes that file. In this range, both files change in several commits.
4. Works from **lazygit**, so no wrapper script around `git bisect`.
5. No `npm install` per step (see "node_modules").

## The idea: clean/smudge filter

Git can run a **filter** on a file whenever it moves the file between the repository and the working folder:

- **smudge** runs when git *writes* the file to disk (checkout). It adds your keys.
- **clean** runs when git *reads* the file from disk to compare or stage it (`status`, `diff`, the "local changes?" check before a checkout). It gives back the original from the repository, so git sees no change.

Result: on disk the file has your values, while git believes the file is exactly the committed version. Requirement 3 is met by design, because there is never a "local change" that could block a checkout. A checkout replaces the file and runs smudge, which adds the keys to the new version.

`assume-unchanged` and `skip-worktree` don't do this. I tested both: current git still refuses the checkout when the content differs.

## Everything stays in this worktree

| Piece | Location | Only bisect-2419? |
| --- | --- | --- |
| Filter script | `.git/worktrees/bisect-2419/bisect-filter.py` | Yes, the worktree's private git dir |
| Your values | `.git/worktrees/bisect-2419/local-overrides.json` | Yes |
| Which files use the filter | `.git/worktrees/bisect-2419/attributes`, via `core.attributesFile` | Yes, set with `--worktree` |
| Filter commands | `.git/worktrees/bisect-2419/config.worktree` | Yes, needs `extensions.worktreeConfig = true` |

Your main checkout and the other worktrees don't see any of it (`git check-attr filter -- <file>` there says `unspecified`). `git worktree remove bisect-2419` deletes all of it. Nothing is committed and nothing is added to `.gitattributes`.

> `~` is your **home folder** (`/Users/anam`), not the system root `/`. Nothing here uses it.

## Setup

### 1. Worktree with a shared node_modules

The worktree already existed with `ClientApp/node_modules` as a **symlink** to the main checkout's `node_modules`, so no install is needed. Then:

```sh
cd /Users/anam/Documents/repos/work/universal__worktrees/bisect-2419
G=$(git rev-parse --absolute-git-dir)                 # .../universal/.git/worktrees/bisect-2419
C="1. Universal.Client/metasonic.Universal.Client/ClientApp"
git config extensions.worktreeConfig true             # already true in this repo
```

### 2. `$G/local-overrides.json`: your values, by file path

```json
{
  "1. Universal.Client/metasonic.Universal.Client/ClientApp/src/assets/appconfig.json": {
    "apiBaseUrl": "https://ecmdev01-hb-t.allgeier-it.de/integrator",
    "proxyBaseUrl": "https://ecmdev01-hb-t.allgeier-it.de/proxy",
    "useSameDomainForProxyUrl": false
  },
  "1. Universal.Client/metasonic.Universal.Client/ClientApp/package.json": {
    "volta": { "node": "16.20.2" }
  }
}
```

### 3. `$G/bisect-filter.py`

```python
#!/usr/bin/env python3
"""Git clean/smudge filter: local-only JSON keys that git never sees as a change.
smudge <path>: stdin = blob from git -> add overrides for <path>
clean  <path>: stdin = working file  -> if it is exactly smudge(index blob), give back the index blob
"""
import json, os, subprocess, sys

OVERRIDES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "local-overrides.json")))

def merge(dst, src):
    for k, v in src.items():
        if isinstance(v, dict) and isinstance(dst.get(k), dict):
            merge(dst[k], v)
        else:
            dst[k] = v

def smudge(text, path):
    keys = OVERRIDES.get(path)
    if not keys:
        return text
    try:
        data = json.loads(text)
    except ValueError:
        return text
    merge(data, keys)
    return json.dumps(data, indent=2, ensure_ascii=False) + "\n"

mode, path = sys.argv[1], sys.argv[2]
raw = sys.stdin.buffer.read()
text = raw.decode("utf-8-sig") if raw else ""
if mode == "smudge":
    sys.stdout.write(smudge(text, path))
else:
    blob = subprocess.run(["git", "cat-file", "blob", ":" + path], capture_output=True)
    if blob.returncode == 0 and smudge(blob.stdout.decode("utf-8-sig"), path) == text:
        sys.stdout.buffer.write(blob.stdout)
    else:
        sys.stdout.buffer.write(raw)
```

### 4. Attributes and filter commands, for this worktree only

```sh
printf '"/%s" filter=bisectlocal\n"/%s" filter=bisectlocal\n' \
  "$C/src/assets/appconfig.json" "$C/package.json" > "$G/attributes"

git config --worktree core.attributesFile "$G/attributes"
git config --worktree filter.bisectlocal.smudge "python3 '$G/bisect-filter.py' smudge %f"
git config --worktree filter.bisectlocal.clean  "python3 '$G/bisect-filter.py' clean %f"
```

### 5. Write the files through the filter once

```sh
git checkout -- "$C/package.json" "$C/src/assets/appconfig.json"   # drop hand edits (the overrides hold the same values)
rm "$C/package.json" "$C/src/assets/appconfig.json"
git checkout -- "$C/package.json" "$C/src/assets/appconfig.json"   # re-created via smudge
```

### 6. Check

```sh
git check-attr filter -- "$C/package.json" "$C/src/assets/appconfig.json"   # → filter: bisectlocal
git status --short                                                             # → empty
grep apiBaseUrl "$C/src/assets/appconfig.json"                                 # → ecmdev01
tail -4 "$C/package.json"                                                      # → "volta": { "node": "16.20.2" }
```

Verified on 2026-12-16: checking out `cf48c91f6`, `955120830`, `244984416`, then back to `bisect-2419`, all worked with no refusal. Both files had the values every time and `git status` was clean. (At old commits, an untracked `src/app/services/generated/` shows up. That's a build output, so it's harmless.) A scratch repo test through `git bisect start/bad/good/reset` behaved the same way.

## Per-step loop (lazygit)

1. Start the bisect in lazygit (`b`): mark `d6f173eb5` bad, `244984416` good, optionally `cf48c91f6` bad.
2. In `ClientApp`, start the dev server once: `npm start`. Volta picks Node 16 from the smudged `package.json`. It keeps running and rebuilds after each checkout.
3. Hard-reload the browser and test "Move to folder".
4. `b` → good / bad in lazygit. The next commit is checked out, and the filter applies the values.
5. Repeat until git prints `<sha> is the first bad commit`. Then `b` → reset.

If a commit doesn't build for unrelated reasons, mark it **skip**.

Optional sanity check after a mark (lazygit's "← current" is the commit bisect *wants*):

```sh
git rev-parse --short HEAD
cut -c1-9 "$(git rev-parse --absolute-git-dir)/BISECT_EXPECTED_REV"     # must match
```

## node_modules is a symlink: no npm install per step

`ClientApp/node_modules` → the main checkout's `node_modules` (develop's packages).

- **Never run `npm install` in the worktree.** It would install old versions into the main checkout's `node_modules` through the link.
- **You don't need to.** Angular stays `11.2.14` and TypeScript `4.0.8` across the whole range (checked at `244984416`, `955120830`, `cf48c91f6`, `d6f173eb5`). Only 4 commits touch `package.json` (ONE-1602, ONE-1684 ×2, ONE-1758), and they're version pins and security fixes.
- If a commit doesn't build because of a missing package, mark it `skip`.
- Check it for another range: `git show <sha>:"$C/package.json" | grep '"@angular/core"'` at both ends. If the major versions differ, a shared `node_modules` is unsafe.

## Line by line

### Setup commands

| Line | What it does | Why |
| --- | --- | --- |
| `G=$(git rev-parse --absolute-git-dir)` | Full path of **this worktree's private** git folder | A linked worktree's `.git` is a *file* pointing here. The folder is never committed and is deleted with the worktree, so it's the right home for everything |
| `C="1. Universal.Client/…/ClientApp"` | Shorthand for the client folder | Path has spaces and a dot, so always quote `"$C/…"` |
| `git config extensions.worktreeConfig true` | Enables per-worktree config files | Without it, `--worktree` writes to the shared config and every worktree would get the filter |
| `printf '"/%s" filter=bisectlocal\n…' … > "$G/attributes"` | Writes an attributes file: "these two paths use the filter `bisectlocal`" | Paths in quotes because of spaces. A leading `/` anchors them to the worktree root, so only these exact files match |
| `git config --worktree core.attributesFile "$G/attributes"` | Makes **only this worktree** read that attributes file | `.git/info/attributes` would be shared by all worktrees. `.gitattributes` would be committed |
| `git config --worktree filter.bisectlocal.smudge "python3 '…' smudge %f"` | Command git runs when it writes a file with that filter. `%f` becomes the file's path | The path tells the script which overrides to apply. Single quotes protect the script path |
| `git config --worktree filter.bisectlocal.clean "python3 '…' clean %f"` | Command git runs when it reads the file to compare or stage it | Makes git see the committed version |
| `git checkout -- <files>` (first) | Throws away hand edits | They'd otherwise count as real changes. The overrides contain the same values |
| `rm <files>` then `git checkout -- <files>` | Forces git to write the files again, through smudge | Git only runs smudge when it actually writes a file. A plain checkout of an "unchanged" file does nothing |

### `local-overrides.json`

| Entry | Meaning |
| --- | --- |
| Top-level keys | Repo-relative file paths, exactly as git passes them via `%f` |
| `apiBaseUrl` | Backend API base. In the repo it's `/integrator` (relative), which would hit `localhost:4200` |
| `proxyBaseUrl` | Proxy base. In the repo it's `/proxy` or `http://yourURL:90/proxy` depending on version |
| `useSameDomainForProxyUrl: false` | Stops the client rewriting the proxy URL to the page's domain |
| `"volta": {"node": "16.20.2"}` | Volta reads this from the nearest `package.json`, so `npm`/`node` in `ClientApp` run on Node 16 |

Nested objects are **merged**: `volta` is added next to everything else, not replacing the file.

### `bisect-filter.py`

| Line(s) | What it does | Why |
| --- | --- | --- |
| `#!/usr/bin/env python3` + docstring | Python 3 script, documents both modes | Run via `python3 …` from the git config anyway |
| `import json, os, subprocess, sys` | JSON, paths, running `git`, args/stdin/stdout | All standard library, nothing to install |
| `OVERRIDES = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "local-overrides.json")))` | Loads `local-overrides.json` from **the script's own folder** | Git runs filters from the worktree root, so a relative path would look in the wrong place |
| `def merge(dst, src):` … | Recursively copies `src` keys into `dst`. Two dicts are merged, anything else is overwritten | Lets `{"volta": {...}}` add to `package.json` without touching other keys, and replaces scalar values like URLs |
| `def smudge(text, path):` | Returns the file text with overrides applied | Shared by both modes, so clean can predict exactly what smudge would write |
| `keys = OVERRIDES.get(path)` / `if not keys: return text` | No overrides for this path → unchanged | Safe if the attribute ever matches another file |
| `try: data = json.loads(text) except ValueError: return text` | Parse the JSON. If it's invalid, pass it through unchanged | A commit with broken JSON must not break the checkout. You'd just see the original values at that step |
| `merge(data, keys)` | Applies your values | |
| `return json.dumps(data, indent=2, ensure_ascii=False) + "\n"` | Serialises with 2-space indent, keeps non-ASCII as is, adds a final newline | Deterministic output, which matters because clean compares against it byte for byte. Formatting may differ from the repo's, but git never sees that |
| `mode, path = sys.argv[1], sys.argv[2]` | `smudge` or `clean`, plus the file path from `%f` | |
| `raw = sys.stdin.buffer.read()` | Reads the whole input as bytes | Git streams the file content via stdin |
| `text = raw.decode("utf-8-sig") if raw else ""` | Bytes → text, dropping a UTF-8 BOM if there is one | Some Windows-edited JSON files have a BOM, and `json.loads` rejects it |
| `if mode == "smudge": sys.stdout.write(smudge(text, path))` | **Checkout:** input is the committed version, output is the version with your values | That output is what lands on disk |
| `blob = subprocess.run(["git", "cat-file", "blob", ":" + path], capture_output=True)` | **Clean:** fetches the version currently in the **index** (`:path` = stage 0) | That's what the file "should" look like to git |
| `if blob.returncode == 0 and smudge(<index version>) == text:` | Is the file on disk exactly what smudge would make from the index version? | If yes, the only difference is your overrides |
| `sys.stdout.buffer.write(blob.stdout)` | …then answer with the index version byte for byte | Git compares the clean output with the index, finds them equal, and reports no change. This is what keeps checkouts from being refused |
| `else: sys.stdout.buffer.write(raw)` | Otherwise pass the disk content through | If **you** edit something else in the file, git still sees that real change. The filter hides only the overrides, never your other work |

## Changing a value later

Edit `$G/local-overrides.json`, then re-write the files:

```sh
rm "$C/package.json" "$C/src/assets/appconfig.json"
git checkout -- "$C/package.json" "$C/src/assets/appconfig.json"
```

To add another file: add a block to `local-overrides.json` and a line to `$G/attributes`, then run the same `rm` + `checkout`.

## Troubleshooting

| Symptom | Cause | Fix |
| --- | --- | --- |
| Values missing after a step | The filter isn't active | `git check-attr filter -- "$C/package.json"` must say `bisectlocal`. Check `git config --worktree --get core.attributesFile` |
| `git status` shows the file modified | File edited by hand, or overrides changed without re-writing | `rm` + `git checkout --` the file |
| Values missing at one commit only | That commit's JSON doesn't parse (pass-through) | Edit by hand for that step, or `skip` |
| Checkout refused for another file | Some other local change | `git status`; discard it |
| Build fails at a commit | Dependencies differ from develop's `node_modules` | `skip`. Don't `npm install` (symlink!) |
| Untracked `src/app/services/generated/` | Build output at old commits | Ignore |
| Wrong Node version | Volta not reading the smudged `package.json` | `node -v` in `ClientApp`. Fallback: `volta run --node 16.20.2 npm start` |

## History: what broke and why

| Version | Approach | What went wrong |
| --- | --- | --- |
| v1 | Save edits as a patch, `post-checkout` hook runs `git apply --3way` | (a) **Refused checkouts:** local edits to `package.json`/`appconfig.json` and a target commit that changes them → git refuses. lazygit still showed `95512083 ← current` while HEAD stayed on develop, so testing would have tested the wrong code. (b) **Conflicts:** the URL lines differ per version (`/proxy`, `http://yourURL:90/proxy`), so `--3way` conflicted and left the file `UU`. A conflicted index blocks *every* later checkout (`you need to resolve your current index first`) |
| v2 | Hook loads the JSON and sets keys. Node via `volta run`, `package.json` untouched | No more conflicts, but still **local changes**, so any commit that changes `appconfig.json` still refuses the checkout. And `package.json` couldn't hold the Volta pin at all |
| v3 | **clean/smudge filter** | Git never sees a change, so it never refuses. Both files are handled, nothing to run per step |

Things I tried and ruled out:

| Option | Why not |
| --- | --- |
| `git update-index --assume-unchanged` | Tested: git still refuses the checkout ("would be overwritten") when the content differs |
| `git update-index --skip-worktree` | Same: checkout fails when the commit changes the file |
| Wrapper script around `git bisect good/bad` | lazygit runs the checkout itself |
| Hooks/attributes in shared `.git/hooks` / `.git/info/attributes` | Would affect every worktree. Use `--worktree` config instead |
| `npm install` per step | Not needed (same Angular/TS). Dangerous with the symlinked `node_modules` |

Also seen: the bisect was once gone (`We are not bisecting`) after a reset in lazygit. The reflog shows `checkout: moving from bisect-2419 to bisect-2419`. Run `git bisect log > file` now and then, so you can `git bisect replay file`.

## Cleanup

```sh
git bisect reset
git worktree remove bisect-2419      # removes the filter, overrides, attributes, config.worktree
```

`extensions.worktreeConfig` can stay `true`. The `bisect-2419` branch stays until `git branch -D bisect-2419`.
