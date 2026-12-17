#!/usr/bin/env bash
# Runs once inside the container after it is created.
# Installs packages with whichever package manager your project uses.
set -e
# node_modules lives in a Docker volume (fast on Windows/macOS). Give it to the "node" user.
sudo chown -R node:node node_modules 2>/dev/null || true
if [ -f pnpm-lock.yaml ]; then
  corepack enable && pnpm install
elif [ -f yarn.lock ]; then
  corepack enable && yarn install
elif [ -f package-lock.json ]; then
  npm ci
elif [ -f package.json ]; then
  npm install
else
  echo "No package.json found yet. Run 'npm init' or create your project, then 'npm install'."
fi
