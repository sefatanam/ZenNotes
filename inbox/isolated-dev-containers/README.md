Isolated dev containers: Node, Angular, .NET
=============================================

Each folder (node, angular, dotnet) holds one ".devcontainer" folder.
Your code runs inside Docker, so nothing from the project installs on your PC.
Saving a file reloads the app (hot reload) on Windows, macOS and Linux.

You need: Docker Desktop (or Docker Engine) running, VS Code, and the
"Dev Containers" extension (ms-vscode-remote.remote-containers).

HOW TO USE
1. Pick the folder that matches your project (node, angular or dotnet).
2. Copy its ".devcontainer" folder into the ROOT of your repo
   (next to package.json or your .csproj / .sln).
   Tip: ".devcontainer" starts with a dot, so turn on "show hidden files".
3. Open the repo in VS Code.
4. Press F1 and run "Dev Containers: Reopen in Container".
   The first time takes a few minutes while it downloads the image
   and installs your packages inside the container.
5. Open a terminal in VS Code (it is already inside the container)
   and run the dev command below.
6. Open the forwarded port in your browser. Edit a file, save, and
   the app reloads.

Most isolated option: instead of opening a folder from your PC, use
"Dev Containers: Clone Repository in Container Volume..." and paste the
repo URL. The code then lives only inside Docker. Hot reload works the
same way, because these setups turn on file polling.

DEV COMMANDS (run inside the container)
- node:    npm run dev        (or: npm start)
           Port 3000, 5173 (Vite) or 8080 is forwarded.
           For Vite, use: npm run dev -- --host 0.0.0.0
           For Express/Nest, make the server listen on 0.0.0.0
           (most read the HOST variable, which is already set).
- angular: npx ng serve --host 0.0.0.0 --poll 2000
           Then open http://localhost:4200
- dotnet:  dotnet watch run --no-launch-profile
           Then open http://localhost:5000
           (--no-launch-profile makes it use port 5000 set here,
            not the port in launchSettings.json)

NOTES
- node and angular keep node_modules in a Docker volume, not in your
  repo folder. That keeps installs fast and off your PC. Don't commit
  node_modules (it should already be in .gitignore).
- To start fresh: F1 -> "Dev Containers: Rebuild Container".
- If you change the Node or .NET version, edit the "image" line in
  devcontainer.json and rebuild.
