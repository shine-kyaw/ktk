// PM2 process definition. Secrets live in /var/www/ktk/.env, never in git.
module.exports = {
  apps: [
    {
      name: "ktk",
      cwd: "/var/www/ktk",
      script: "node_modules/next/dist/bin/next",
      // Port 3000 stays private because the firewall only opens 22, 80 and 443.
      args: "start -p 3000",
      env: { NODE_ENV: "production" },
      max_memory_restart: "1200M",
    },
  ],
};
