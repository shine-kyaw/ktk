#!/usr/bin/env bash
# Runs every minute from /etc/cron.d/ktk-autodeploy, as the 'deploy' user.
# Asks GitHub for the tip of main; if it is a commit we have not deployed yet,
# runs deploy/deploy.sh. A commit whose build fails is remembered and not
# retried until a newer commit arrives, so a broken push cannot loop.
set -uo pipefail

APP_DIR=/var/www/ktk
STATE_DIR=/var/lib/ktk-deploy
LOG=/var/log/ktk-deploy.log
mkdir -p "$STATE_DIR" 2>/dev/null || true

# One run at a time (a build takes minutes; cron fires every minute).
exec 9>"$STATE_DIR/lock"
flock -n 9 || exit 0

cd "$APP_DIR" || exit 1
remote=$(git ls-remote origin refs/heads/main 2>/dev/null | cut -f1)
[ -n "$remote" ] || exit 0   # GitHub unreachable: try again next minute

deployed=$(cat "$STATE_DIR/deployed" 2>/dev/null || true)
failed=$(cat "$STATE_DIR/failed" 2>/dev/null || true)

if [ -z "$deployed" ]; then
  # First run: adopt whatever is live now instead of rebuilding for nothing.
  git rev-parse HEAD > "$STATE_DIR/deployed"
  exit 0
fi
[ "$remote" = "$deployed" ] && exit 0
[ "$remote" = "$failed" ] && exit 0

{
  echo "=== $(date -u +%FT%TZ) deploying $remote (was $deployed) ==="
  if bash "$APP_DIR/deploy/deploy.sh"; then
    git rev-parse HEAD > "$STATE_DIR/deployed"
    rm -f "$STATE_DIR/failed"
    echo "=== $(date -u +%FT%TZ) deployed $(git rev-parse --short HEAD) ==="
  else
    echo "$remote" > "$STATE_DIR/failed"
    echo "=== $(date -u +%FT%TZ) FAILED for $remote - will wait for a newer commit ==="
  fi
} >> "$LOG" 2>&1
