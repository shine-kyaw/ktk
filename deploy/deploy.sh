#!/usr/bin/env bash
# Run as the 'deploy' user. Used by hand and by GitHub Actions.
# Pulls main, installs, builds (the build runs the database migration and the
# one-time seed, see scripts/migrate-if-configured.mjs) and reloads the site.
set -euo pipefail
cd /var/www/ktk
[ -f .env ] || { echo "Missing /var/www/ktk/.env - run deploy/server-setup.sh first"; exit 1; }
set -a; . ./.env; set +a
git fetch --prune origin main
git reset --hard origin/main
npm ci --no-audit --no-fund
NODE_OPTIONS=--max-old-space-size=1800 npm run build
pm2 startOrReload deploy/ecosystem.config.cjs --update-env
pm2 save
