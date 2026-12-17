
# **Step-by-step: Automatically preserve local development changes across Git worktrees**

The document describes a **Git clean/smudge filter (Version 3)** to solve your problem.

The key idea is that you should not use a patch file with `git stash`, `post-checkout` hooks, or manual `git apply` for this particular requirement.

Instead, configure Git so that:

- Your local development values are automatically applied whenever Git checks out a file.
- Git never considers those specific local overrides as modifications.
- Your changes survive branch switching, worktree creation, and Git bisect.
- Your actual code changes are still tracked normally.
- Each worktree can have its own independent configuration.

This is particularly useful when you have tracked configuration files that need local modifications but must never be committed.

Pasted text.txt

## **1. Understand how it works**

Imagine your repository contains:

```
ClientApp/
├── package.json
└── src/
    └── assets/
        └── appconfig.json
```

You want to change these files locally:

**appconfig.json**

```
{
  "apiBaseUrl": "https://your-local-server.com",
  "proxyBaseUrl": "https://your-local-server.com/proxy"
}
```

**package.json**

```
{
  "volta": {
    "node": "16.20.2"
  }
}
```

But you don't want Git to track these modifications.

A clean/smudge filter works like this:

**Git repository**

Original committed files

**Smudge filter**

Automatically adds your local values

**Your working directory**

Contains your local development configuration

**Clean filter**

Removes the effect of your local overrides when Git compares files

**Git sees the original committed files**

Working tree clean

This means Git can switch between commits without refusing checkout because of those local overrides.

## **2. Create a separate worktree**

First, create your worktree as usual.

From your main repository:

```
git worktree add ../universal__worktrees/dev-local -b dev-local
```

Navigate into it:

```
cd ../universal__worktrees/dev-local
```

You now have a separate working directory.

## **3. Enable worktree-specific Git configuration**

Run:

```
git config extensions.worktreeConfig true
```

This is important.

Without it, your filter configuration could affect other worktrees.

Next, get the private Git directory of the current worktree:

```
G=$(git rev-parse --absolute-git-dir)
```

For example:

```
/repository/.git/worktrees/dev-local
```

All your configuration files and scripts will live inside this directory.

They will not be committed to your repository.

## **4. Create your local overrides file**

Create a file inside the private Git directory:

```
cat > "$G/local-overrides.json" <<'EOF'
{
  "ClientApp/src/assets/appconfig.json": {
    "apiBaseUrl": "https://your-local-server.com",
    "proxyBaseUrl": "https://your-local-server.com/proxy",
    "useSameDomainForProxyUrl": false
  },
  "ClientApp/package.json": {
    "volta": {
      "node": "16.20.2"
    }
  }
}
EOF
```

Replace the example paths and values with your actual project configuration.

**Important:** The paths must be relative to the repository root, not your current directory.

You can add as many files as you need.

For example:

```
{
  "ClientApp/src/assets/appconfig.json": {
    "apiBaseUrl": "https://dev-server.com"
  },
  "ClientApp/package.json": {
    "volta": {
      "node": "16.20.2"
    }
  },
  "ClientApp/src/environments/environment.ts": {
    "production": false
  }
}
```

The example above assumes all files contain valid JSON. The filter script in the next step only supports JSON.

## **5. Create the clean/smudge filter script**

Create:

```
nano "$G/bisect-filter.py"
```

Paste the following complete Python script:

```
        if isinstance(value, dict) and isinstance(dst.get(key), dict):            merge(dst[key], value)        else:            dst[key] = valuedef smudge(content, path):    overrides = OVERRIDES.get(path)    if not overrides:        return content    try:        data = json.loads(content)    except ValueError:        return content    merge(data, overrides)    return json.dumps(        data,        indent=2,        ensure_ascii=False    ) + "\n"mode, path = sys.argv[1], sys.argv[2]raw = sys.stdin.buffer.read()content = raw.decode("utf-8-sig") if raw else ""if mode == "smudge":    sys.stdout.write(smudge(content, path))else:    blob = subprocess.run(        ["git", "cat-file", "blob", ":" + path],        capture_output=True    )    if (        blob.returncode == 0        and smudge(blob.stdout.decode("utf-8-sig"), path) == content    ):        sys.stdout.buffer.write(blob.stdout)    else:        sys.stdout.buffer.write(raw)
```

Save the file.

What this script does:

| Function   | Responsibility                                                                         |
| ---------- | -------------------------------------------------------------------------------------- |
| `smudge()` | Adds your local configuration values.                                                  |
| `merge()`  | Merges nested JSON objects without destroying existing properties.                     |
| `clean`    | Makes Git see the original indexed version when the only difference is your overrides. |
| `cat-file` | Reads the original file from Git's index.                                              |

One important detail: if you manually change something else in the file, the filter does not automatically hide that unrelated modification.

## **6. Configure Git attributes**

Now tell Git which files should use the filter.

Run:

```
C="ClientApp"

printf '"/%s" filter=devlocal\n"/%s" filter=devlocal\n' \
  "$C/package.json" \
  "$C/src/assets/appconfig.json" \
  > "$G/attributes"
```

If your project has a different directory structure, adjust `C`.

Now register the attributes file:

```
git config --worktree core.attributesFile "$G/attributes"
```

Configure the smudge filter:

```
git config --worktree filter.devlocal.smudge \
  "python3 '$G/bisect-filter.py' smudge %f"
```

Configure the clean filter:

```
git config --worktree filter.devlocal.clean \
  "python3 '$G/bisect-filter.py' clean %f"
```

Your configuration is now isolated to this worktree.

## **7. Apply the local changes for the first time**

This step is important because Git doesn't necessarily rewrite files that haven't changed during checkout.

Run:

```
git checkout -- "$C/package.json" "$C/src/assets/appconfig.json"
```

Then force Git to recreate the files through the smudge filter:

```
rm "$C/package.json" "$C/src/assets/appconfig.json"

git checkout -- "$C/package.json" "$C/src/assets/appconfig.json"
```

Now Git should recreate the files with your local values.

## **8. Verify everything**

Run these commands:

**Check whether the filter is active:**

```
git check-attr filter -- \
  "$C/package.json" \
  "$C/src/assets/appconfig.json"
```

Expected:

```
ClientApp/package.json: filter: devlocal
ClientApp/src/assets/appconfig.json: filter: devlocal
```

**Check Git status:**

```
git status --short
```

Expected:

```
(empty)
```

**Check your local configuration:**

```
grep apiBaseUrl "$C/src/assets/appconfig.json"
```

Expected:

```
"apiBaseUrl": "https://your-local-server.com",
```

And:

```
grep -A2 '"volta"' "$C/package.json"
```

Your local Node version should appear.



Expected result

&#x20;Your local configuration exists in the files, but Git reports no modifications.



## **9. What happens when you switch branches or create another worktree?**

Once configured, switching between commits in this worktree automatically applies the overrides whenever Git rewrites those files.

For example:

```
git checkout develop
git checkout feature/my-feature
git checkout another-branch
```

You don't need to run:

```
git stash
git stash pop
```

You also don't need to manually apply a patch after every checkout.

**However, there is an important distinction:** this configuration belongs to one worktree. If you create another worktree, it does not automatically inherit the filter.

For example:

```
git worktree add ../feature-worktree feature/my-feature
```

You must configure that new worktree separately if you want the same behavior there. Set up its filter and then force-rewrite the relevant files.

This is intentional: it prevents one worktree's development configuration from unexpectedly affecting another.

## **10. What about automatically stashing before pull and popping afterward?**

Your original requirement also mentioned:

> Once pull automatically get stash and then stash pop.

The clean/smudge approach handles a slightly different problem:

| Requirement                                 | Clean/smudge filter               |
| ------------------------------------------- | --------------------------------- |
| Preserve local configuration                | Yes                               |
| Survive branch switching                    | Yes                               |
| Survive worktree checkouts                  | Yes, once configured per worktree |
| Avoid accidentally committing overrides     | Yes, for the configured files     |
| Automatically stash before pull             | Not needed for these overrides    |
| Automatically stash/pop actual code changes | No                                |
| Preserve unrelated manual modifications     | Yes, Git still sees them          |

I recommend separating these two concerns:

1. **Permanent local development configuration:** clean/smudge filters.
2. **Temporary actual code modifications:** Git stash when necessary.

Don't combine both into one automatic stash/pop mechanism. Stash can introduce conflicts when tracked files change between commits, which is precisely the problem you're trying to avoid.

## **11. Changing your local configuration later**

Suppose you want to change your backend URL.

Edit:

```
nano "$G/local-overrides.json"
```

Then regenerate the affected files:

```
rm "$C/src/assets/appconfig.json"

git checkout -- "$C/src/assets/appconfig.json"
```

The new value will automatically appear.

## **12. Troubleshooting**

| Problem                                 | Solution                                       |
| --------------------------------------- | ---------------------------------------------- |
| Local values disappear                  | Check `git check-attr filter`                  |
| Git reports modified files              | Recreate them using `rm` + `git checkout`      |
| Checkout still refuses                  | Check `git status` for unrelated modifications |
| JSON values don't apply                 | Check whether the JSON is valid                |
| Node version is incorrect               | Check `node -v` and Volta configuration        |
| Another worktree doesn't have overrides | Configure its filter separately                |

## **13. Final cleanup**

When you no longer need the dedicated worktree:

```
git worktree remove ../universal__worktrees/dev-local
```

Its private configuration, filter script, attributes and overrides will be removed with it.

## **My recommendation for your Git workflow**

## **Use clean/smudge filters**

Recommended approach

This is the approach demonstrated in your document, and it directly solves the checkout-blocking problem.

**Avoid these approaches for this particular problem:**

- `git update-index --assume-unchanged`
- `git update-index --skip-worktree`
- `post-checkout` hooks with `git apply`
- Repeated manual `git stash` / `git stash pop`
- Shared `.git/info/attributes` when isolation between worktrees matters

**One final consideration:** The supplied implementation is specifically designed for JSON configuration files. If you also want to preserve local changes in `.env`, YAML, XML, or other file formats, the filter script needs to be extended for those formats.

The central lesson is that you should make Git transform files automatically rather than trying to hide modifications that Git already considers local changes. That is what makes this approach much more reliable for frequent branch switching and worktree-based development.&#x20;

Pasted text.txt
