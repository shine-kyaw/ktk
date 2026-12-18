#!/usr/bin/env bash
# One-time setup for a fresh Ubuntu 24.04 DigitalOcean Droplet. Run as root:
#   bash server-setup.sh <domain-or-server-ip>
#
# Installs nginx, Node 22, PM2 and PostgreSQL, creates the database and a
# non-root `deploy` user, and writes /var/www/ktk/.env with a freshly generated
# database password and PAYLOAD_SECRET. Neither is ever printed. Safe to re-run:
# it will not overwrite an existing .env or database.
set -euo pipefail
SERVER_NAME="${1:?usage: bash server-setup.sh <domain-or-server-ip>}"
APP_DIR=/var/www/ktk

export DEBIAN_FRONTEND=noninteractive NEEDRESTART_MODE=a
APT_OPTS=(-y -o Dpkg::Options::=--force-confold -o Dpkg::Options::=--force-confdef)
apt-get update -y && apt-get upgrade "${APT_OPTS[@]}"
apt-get install "${APT_OPTS[@]}" nginx git ufw curl ca-certificates openssl \
  certbot python3-certbot-nginx postgresql postgresql-contrib

# Swap: `next build` needs more than 2 GB of RAM at its peak.
if ! swapon --show | grep -q .; then
  fallocate -l 3G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

# Node 22 LTS + PM2
if ! command -v node >/dev/null; then
  curl -fsSL https://deb.nodesource.com/setup_22.x | bash -
  apt-get install "${APT_OPTS[@]}" nodejs
fi
command -v pm2 >/dev/null || npm install -g pm2

# Non-root deploy user (inherits root's authorized SSH keys)
id deploy >/dev/null 2>&1 || adduser --disabled-password --gecos "" deploy
mkdir -p /home/deploy/.ssh
cp /root/.ssh/authorized_keys /home/deploy/.ssh/authorized_keys
chown -R deploy:deploy /home/deploy/.ssh && chmod 700 /home/deploy/.ssh && chmod 600 /home/deploy/.ssh/authorized_keys
mkdir -p "$APP_DIR" && chown deploy:deploy "$APP_DIR"

# PostgreSQL: listens on localhost only (the default), one database for the site.
if [ ! -f "$APP_DIR/.env" ]; then
  DB_PASS="$(openssl rand -hex 24)"
  SECRET="$(openssl rand -hex 32)"
  if ! sudo -u postgres psql -tAc "SELECT 1 FROM pg_roles WHERE rolname='ktk'" | grep -q 1; then
    sudo -u postgres psql -qc "CREATE ROLE ktk LOGIN PASSWORD '${DB_PASS}'"
  else
    sudo -u postgres psql -qc "ALTER ROLE ktk PASSWORD '${DB_PASS}'"
  fi
  sudo -u postgres psql -tAc "SELECT 1 FROM pg_database WHERE datname='ktk'" | grep -q 1 \
    || sudo -u postgres createdb -O ktk ktk
  umask 077
  cat > "$APP_DIR/.env" <<ENV
DATABASE_URL=postgres://ktk:${DB_PASS}@127.0.0.1:5432/ktk
PAYLOAD_SECRET=${SECRET}
DATABASE_POOL_MAX=3
NEXT_PUBLIC_SITE_URL=http://${SERVER_NAME}
ENV
  chown deploy:deploy "$APP_DIR/.env" && chmod 600 "$APP_DIR/.env"
  unset DB_PASS SECRET
fi

# Nightly database backup, kept for 14 days.
mkdir -p /var/backups/ktk && chown postgres:postgres /var/backups/ktk
cat > /etc/cron.d/ktk-db-backup <<'CRON'
17 3 * * * postgres pg_dump -Fc ktk > /var/backups/ktk/ktk-$(date +\%F).dump && find /var/backups/ktk -name 'ktk-*.dump' -mtime +14 -delete
CRON

# Firewall: SSH, HTTP, HTTPS only. Postgres and port 3000 stay private.
ufw allow OpenSSH && ufw allow 'Nginx Full' && ufw --force enable

# Nginx reverse proxy -> Next.js on port 3000
cat > /etc/nginx/sites-available/ktk <<NGINX
server {
    listen 80;
    server_name ${SERVER_NAME};
    client_max_body_size 25m;
    location / {
        proxy_pass http://127.0.0.1:3000;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto \$scheme;
    }
}
NGINX
ln -sf /etc/nginx/sites-available/ktk /etc/nginx/sites-enabled/ktk
rm -f /etc/nginx/sites-enabled/default
nginx -t && systemctl reload nginx

# PM2 restarts the site on reboot
env PATH="$PATH:/usr/bin" pm2 startup systemd -u deploy --hp /home/deploy

# Auto-deploy: every minute the 'deploy' user checks GitHub for a new commit on main
install -d -o deploy -g deploy /var/lib/ktk-deploy
install -o deploy -g deploy -m 640 /dev/null /var/log/ktk-deploy.log
cat > /etc/cron.d/ktk-autodeploy <<'CRON'
* * * * * deploy bash /var/www/ktk/deploy/autodeploy.sh
CRON
chmod 644 /etc/cron.d/ktk-autodeploy

echo "Server ready. Next (as 'deploy'): add a GitHub read-only deploy key, clone into $APP_DIR, run deploy/deploy.sh"
[ -f /var/run/reboot-required ] && echo "A reboot is required to finish kernel updates."
true
