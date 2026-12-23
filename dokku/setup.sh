#!/usr/bin/env bash
# запускаем от ubuntu на отдельной учебной виртуалке
set -euo pipefail
if ! command -v dokku >/dev/null; then
  curl -fsSL https://dokku.com/bootstrap.sh -o /tmp/visits-bootstrap.sh
  sudo DOKKU_TAG=v0.38.27 bash /tmp/visits-bootstrap.sh
fi
if ! sudo dokku plugin:list | grep -qw redis; then
  sudo dokku plugin:install https://github.com/dokku/dokku-redis.git
fi
sudo dokku apps:exists demo-app || sudo dokku apps:create demo-app
sudo dokku domains:enable demo-app
sudo dokku domains:set demo-app 127.0.0.1 localhost
sudo dokku ports:set demo-app http:80:8000
sudo dokku git:set demo-app deploy-branch main
sudo dokku redis:exists demo-app-redis || sudo dokku redis:create demo-app-redis
sudo dokku redis:linked demo-app-redis demo-app || sudo dokku redis:link demo-app-redis demo-app
id visits-runner >/dev/null 2>&1 || sudo useradd -m -s /bin/bash visits-runner
sudo -Hu visits-runner bash -c '
  mkdir -p ~/.ssh && chmod 700 ~/.ssh
  test -f ~/.ssh/id_ed25519 || ssh-keygen -q -t ed25519 -N "" -f ~/.ssh/id_ed25519
  echo "127.0.0.1 $(cat /etc/ssh/ssh_host_ed25519_key.pub)" > ~/.ssh/known_hosts'
if ! sudo dokku ssh-keys:list | grep -q visits-runner; then
  sudo cat /home/visits-runner/.ssh/id_ed25519.pub | sudo dokku ssh-keys:add visits-runner
fi
