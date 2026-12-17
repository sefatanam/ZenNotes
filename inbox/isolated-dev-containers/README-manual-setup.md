# Build an isolated dev container by hand

This guide has you type every file yourself, one small step at a time.
At the end, your app runs inside Docker, nothing for it gets installed on your PC, and saving a file reloads the app.

There are three tracks. Do only the one you need:

- [Part A: Node (Express, Nest, Vite, React and so on)](#part-a-node)
- [Part B: Angular](#part-b-angular)
- [Part C: .NET (ASP.NET Core)](#part-c-net)

---

## Before you start

1. **Docker**
   - Windows: install Docker Desktop and turn on "Use the WSL 2 based engine" in its settings.
   - macOS: install Docker Desktop.
   - Linux: install Docker Engine, then run `sudo usermod -aG docker $USER` and log out and back in.
   - Check it works: run `docker run hello-world` in a terminal. You should see "Hello from Docker!".
2. **VS Code** with one extension: **Dev Containers** (made by Microsoft, id `ms-vscode-remote.remote-containers`).
3. **A project folder** (your repo) open in VS Code.

> **Hidden folder tip:** the folder you'll make is called `.devcontainer`. Names that start with a dot are hidden.
> - VS Code's Explorer shows it anyway.
> - Windows File Explorer: View > Show > Hidden items.
> - macOS Finder: press Cmd + Shift + . (dot).
> - Linux terminal: use `ls -a`.

### How the file works (read once)

- `devcontainer.json` is plain JSON. Every setting is `"key": value`.
- Settings are separated by commas. The **last** setting has **no** comma after it. Most mistakes are a missing or extra comma.
- VS Code reads this file when you choose **Reopen in Container** and builds a container from it.

---

## Part A: Node

### A1. Make the folder and file

1. In your project root (next to `package.json`), create a folder named `.devcontainer`.
2. Inside it, create a file named `devcontainer.json`.

### A2. Start with the image

Type this and save:

```json
{
  "name": "Node (isolated)",
  "image": "mcr.microsoft.com/devcontainers/javascript-node:24-bookworm"
}
```

- `name`: the label VS Code shows in the bottom-left corner.
- `image`: a ready Linux machine with Node 24, npm and git. Your PC never needs Node installed.

### A3. Run as a normal user

Add a comma after the `image` line, then add:

```json
  "remoteUser": "node"
```

- `remoteUser`: work as the user `node`, not as root, so files you create aren't owned by root.

### A4. Keep node_modules inside Docker

Add a comma, then:

```json
  "mounts": [
    "source=${localWorkspaceFolderBasename}-node_modules,target=${containerWorkspaceFolder}/node_modules,type=volume"
  ]
```

- `mounts`: puts `node_modules` in a Docker volume instead of your project folder.
- Why: thousands of package files stay off your PC, and installs are much faster on Windows and macOS.

### A5. Turn on hot reload

Add a comma, then:

```json
  "containerEnv": {
    "HOST": "0.0.0.0",
    "CHOKIDAR_USEPOLLING": "true",
    "WATCHPACK_POLLING": "true",
    "NODEMON_LEGACY_WATCH": "true"
  }
```

- `containerEnv`: environment variables set inside the container.
- `HOST=0.0.0.0`: makes dev servers listen to the outside of the container, so your browser can reach them.
- The other three make file watchers (Vite, webpack, nodemon) **check files every second** instead of waiting for change events. Change events often don't cross from Windows or macOS into Docker. Polling always works.

### A6. Open the ports

Add a comma, then:

```json
  "forwardPorts": [3000, 5173]
```

- `forwardPorts`: connects a port inside the container to `localhost` on your PC.
- 3000 is common for Express/Nest/Next. 5173 is Vite. Change the numbers to match your app.

### A7. Install packages automatically

Add a comma, then:

```json
  "postCreateCommand": "sudo chown node node_modules && npm install"
```

- `postCreateCommand`: runs once, right after the container is first built.
- `sudo chown node node_modules`: Docker creates the volume owned by root, so this hands it to your user.
- `npm install`: installs your packages **inside** the container. Using pnpm? Write `corepack enable && pnpm install` instead of `npm install`.

### A8. Check your whole file

It should now look like this:

```json
{
  "name": "Node (isolated)",
  "image": "mcr.microsoft.com/devcontainers/javascript-node:24-bookworm",
  "remoteUser": "node",
  "mounts": [
    "source=${localWorkspaceFolderBasename}-node_modules,target=${containerWorkspaceFolder}/node_modules,type=volume"
  ],
  "containerEnv": {
    "HOST": "0.0.0.0",
    "CHOKIDAR_USEPOLLING": "true",
    "WATCHPACK_POLLING": "true",
    "NODEMON_LEGACY_WATCH": "true"
  },
  "forwardPorts": [3000, 5173],
  "postCreateCommand": "sudo chown node node_modules && npm install"
}
```

### A9. Open it in the container

1. Press **F1** (or Ctrl/Cmd + Shift + P).
2. Run **Dev Containers: Reopen in Container**.
3. Wait. The first time downloads the image and runs `npm install` (a few minutes).
4. When it's done, the bottom-left corner says **Dev Container: Node (isolated)**.

### A10. Run the app

Open a terminal in VS Code (Ctrl + `). It's already inside the container. Run your dev script:

```bash
npm run dev
```

- Vite: `npm run dev -- --host 0.0.0.0`
- Express/Nest: make sure the server listens on `0.0.0.0` (or reads `process.env.HOST`).

Open the forwarded port in your browser, for example http://localhost:3000.

### A11. Test hot reload

1. Change some text in a file and save.
2. The terminal shows a restart or rebuild, and the browser updates.
3. Doesn't happen? See [If something goes wrong](#if-something-goes-wrong).

---

## Part B: Angular

Same idea as Node, with Angular's port and serve flags.

### B1. Make the folder and file

In your project root (next to `angular.json`), create `.devcontainer/devcontainer.json`.

### B2. Image and user

```json
{
  "name": "Angular (isolated)",
  "image": "mcr.microsoft.com/devcontainers/javascript-node:24-bookworm",
  "remoteUser": "node"
}
```

- Same Node image as Part A. The Angular CLI comes from your project's packages, so nothing global is needed.

### B3. Keep node_modules inside Docker

Add a comma, then:

```json
  "mounts": [
    "source=${localWorkspaceFolderBasename}-node_modules,target=${containerWorkspaceFolder}/node_modules,type=volume"
  ]
```

### B4. Hot reload settings

Add a comma, then:

```json
  "containerEnv": {
    "CHOKIDAR_USEPOLLING": "true",
    "WATCHPACK_POLLING": "true",
    "NG_CLI_ANALYTICS": "false"
  }
```

- The polling variables help watchers notice saves.
- `NG_CLI_ANALYTICS=false`: stops the CLI asking about analytics on first run.

### B5. Port 4200

Add a comma, then:

```json
  "forwardPorts": [4200]
```

### B6. Install packages

Add a comma, then:

```json
  "postCreateCommand": "sudo chown node node_modules && npm install"
```

### B7. Check your whole file

```json
{
  "name": "Angular (isolated)",
  "image": "mcr.microsoft.com/devcontainers/javascript-node:24-bookworm",
  "remoteUser": "node",
  "mounts": [
    "source=${localWorkspaceFolderBasename}-node_modules,target=${containerWorkspaceFolder}/node_modules,type=volume"
  ],
  "containerEnv": {
    "CHOKIDAR_USEPOLLING": "true",
    "WATCHPACK_POLLING": "true",
    "NG_CLI_ANALYTICS": "false"
  },
  "forwardPorts": [4200],
  "postCreateCommand": "sudo chown node node_modules && npm install"
}
```

### B8. Open, run, test

1. F1 > **Dev Containers: Reopen in Container**, then wait.
2. In the VS Code terminal run:

   ```bash
   npx ng serve --host 0.0.0.0 --poll 2000
   ```

   - `--host 0.0.0.0`: lets your browser reach the server inside the container.
   - `--poll 2000`: checks for changed files every 2 seconds. This is what makes hot reload reliable in Docker.
3. Open http://localhost:4200.
4. Edit a component's text, save, and watch the page update.

> Tip: put that command in `package.json` as `"start:docker": "ng serve --host 0.0.0.0 --poll 2000"` so you can run `npm run start:docker`.

---

## Part C: .NET

### C1. Make the folder and file

In your project root (next to your `.sln` or `.csproj`), create `.devcontainer/devcontainer.json`.

### C2. Image and user

```json
{
  "name": ".NET (isolated)",
  "image": "mcr.microsoft.com/devcontainers/dotnet:10.0",
  "remoteUser": "vscode"
}
```

- `image`: Linux with the .NET 10 SDK. Using .NET 8 or 9? Change `10.0` to `8.0` or `9.0`.
- `remoteUser`: this image's normal user is called `vscode`.

### C3. Hot reload and the web address

Add a comma, then:

```json
  "containerEnv": {
    "DOTNET_USE_POLLING_FILE_WATCHER": "true",
    "DOTNET_WATCH_RESTART_ON_RUDE_EDIT": "true",
    "ASPNETCORE_URLS": "http://0.0.0.0:5000",
    "ASPNETCORE_ENVIRONMENT": "Development"
  }
```

- `DOTNET_USE_POLLING_FILE_WATCHER`: makes `dotnet watch` check files on a timer, so saves are noticed inside Docker.
- `DOTNET_WATCH_RESTART_ON_RUDE_EDIT`: when a change can't be hot-patched, restart automatically instead of asking you.
- `ASPNETCORE_URLS`: listen on port 5000 on all addresses, so your browser can reach it.
- `ASPNETCORE_ENVIRONMENT`: turns on developer error pages.

### C4. Port 5000

Add a comma, then:

```json
  "forwardPorts": [5000]
```

### C5. Restore packages

Add a comma, then:

```json
  "postCreateCommand": "dotnet restore"
```

- Downloads your NuGet packages inside the container.

### C6. Add the C# extension inside the container

Add a comma, then:

```json
  "customizations": {
    "vscode": {
      "extensions": ["ms-dotnettools.csdevkit"]
    }
  }
```

- Extensions run inside the container too, so you list them here. C# Dev Kit gives you IntelliSense and debugging.

### C7. Check your whole file

```json
{
  "name": ".NET (isolated)",
  "image": "mcr.microsoft.com/devcontainers/dotnet:10.0",
  "remoteUser": "vscode",
  "containerEnv": {
    "DOTNET_USE_POLLING_FILE_WATCHER": "true",
    "DOTNET_WATCH_RESTART_ON_RUDE_EDIT": "true",
    "ASPNETCORE_URLS": "http://0.0.0.0:5000",
    "ASPNETCORE_ENVIRONMENT": "Development"
  },
  "forwardPorts": [5000],
  "postCreateCommand": "dotnet restore",
  "customizations": {
    "vscode": {
      "extensions": ["ms-dotnettools.csdevkit"]
    }
  }
}
```

### C8. Open, run, test

1. F1 > **Dev Containers: Reopen in Container**, then wait.
2. In the VS Code terminal run:

   ```bash
   dotnet watch run --no-launch-profile
   ```

   - `--no-launch-profile`: ignores the port in `Properties/launchSettings.json` and uses port 5000 from your settings.
   - If your solution has several projects, add `--project src/YourApi` (the path to the web project).
3. Open http://localhost:5000 (or `/swagger` or `/weatherforecast`, depending on your template).
4. Change a controller's return text, save, and refresh the page.

---

## Most isolated option

Above, your code stays in a folder on your PC and the container reads it. To keep even the code inside Docker:

1. Make sure `.devcontainer/devcontainer.json` is committed and pushed to your repo.
2. In VS Code: F1 > **Dev Containers: Clone Repository in Container Volume...**
3. Paste your repo URL.

Hot reload works the same way, because you turned on polling.

---

## If something goes wrong

| Problem | Fix |
|---|---|
| "Reopen in Container" fails right away | Docker isn't running. Start Docker Desktop and try again. |
| Error about the JSON file | Look for a missing comma between settings, or an extra comma after the last one. |
| Browser says "can't connect" | The server is listening on `localhost` inside the container. Use `--host 0.0.0.0` (Node/Angular) or check `ASPNETCORE_URLS` (.NET). |
| Wrong port | Add your app's port to `forwardPorts`, then F1 > **Dev Containers: Rebuild Container**. |
| Saving doesn't reload | Check the polling settings, and for Angular make sure you used `--poll 2000`. |
| `EACCES` / permission error on node_modules | The `sudo chown node node_modules` part is missing from `postCreateCommand`. Add it and rebuild. |
| You changed devcontainer.json | Run F1 > **Dev Containers: Rebuild Container** so the change takes effect. |
