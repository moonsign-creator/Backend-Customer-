#!/usr/bin/env bash
# One-time setup for a fresh Ubuntu 22.04/24.04 server (Oracle Cloud Always Free ARM works).
# Run as the default user:  bash deploy/server-setup.sh
set -euo pipefail

# Docker Engine + Compose plugin
if ! command -v docker >/dev/null; then
  curl -fsSL https://get.docker.com | sudo sh
  sudo usermod -aG docker "$USER"
fi

# Oracle's Ubuntu images block everything except SSH in iptables, even when the
# cloud Security List allows it. Open HTTP/HTTPS and keep the rule across reboots.
if sudo iptables -L INPUT -n | grep -q "REJECT"; then
  sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 80 -j ACCEPT
  sudo iptables -I INPUT 6 -m state --state NEW -p tcp --dport 443 -j ACCEPT
  sudo iptables -I INPUT 6 -m state --state NEW -p udp --dport 443 -j ACCEPT
  sudo DEBIAN_FRONTEND=noninteractive apt-get install -y iptables-persistent
  sudo netfilter-persistent save
fi

# Swap as a safety net for builds on small machines
if ! swapon --show | grep -q .; then
  sudo fallocate -l 2G /swapfile && sudo chmod 600 /swapfile
  sudo mkswap /swapfile && sudo swapon /swapfile
  echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab
fi

# Daily Postgres backup kept for 7 days in ~/backups
mkdir -p "$HOME/backups"
CRON="0 3 * * * cd $(pwd) && docker compose -f deploy/docker-compose.prod.yml --env-file deploy/.env.prod exec -T postgres pg_dump -U namya namya | gzip > $HOME/backups/namya-\$(date +\%F).sql.gz && find $HOME/backups -name '*.sql.gz' -mtime +7 -delete"
( crontab -l 2>/dev/null | grep -v namya-; echo "$CRON" ) | crontab -

echo "Done. Log out and back in (for the docker group), then follow DEPLOY.md step 4."
