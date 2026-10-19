#!/usr/bin/env bash
# Pulls this repo and the apps, then rebuilds whatever changed. Runs every 5 minutes.
set -euo pipefail

root=/opt/portfolio
infra=$root/infra

pull() { # directory, url
  if [ -d "$1/.git" ]; then
    git -C "$1" fetch -q --depth 1 origin HEAD && git -C "$1" reset -q --hard FETCH_HEAD
  else
    git clone -q --depth 1 "$2" "$1"
  fi
}

main() {
  export GIT_TERMINAL_PROMPT=0
  local before after
  before=$(git -C "$infra" rev-parse HEAD)
  pull "$infra" "" || echo "infra: could not pull, keeping the current version"
  after=$(git -C "$infra" rev-parse HEAD)
  if [ "$before" != "$after" ]; then
    bash "$infra/vm/install.sh"
    exec bash "$infra/vm/sync.sh"
  fi

  "$root/venv/bin/python" "$infra/vm/cloud.py" env

  pull "$root/apps/caching-proxy" https://github.com/Munashe-Njanji/caching-proxy.git \
    || echo "caching-proxy: could not pull"

  export GIT_SSH_COMMAND="ssh -i $root/ssh/notes -o IdentitiesOnly=yes -o StrictHostKeyChecking=accept-new -o BatchMode=yes"
  pull "$root/apps/notes" git@github.com:Munashe-Njanji/note_api.git 2>/dev/null \
    || echo "notes: no access yet (add the deploy key in GitHub)"

  local compose=(docker compose --project-name portfolio --env-file "$root/secrets/env" -f "$infra/vm/compose.yml")
  [ -d "$root/apps/notes/.git" ] && compose+=(--profile notes)
  "${compose[@]}" up -d --build --remove-orphans
  # A bind-mounted Caddyfile change needs an explicit reload.
  "${compose[@]}" exec -T caddy caddy reload --config /etc/caddy/Caddyfile || true
  docker image prune -f >/dev/null
}
main "$@"
exit
