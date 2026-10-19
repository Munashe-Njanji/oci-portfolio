#!/usr/bin/env bash
# Prepares the server. Safe to run again: sync.sh calls it after every repo change.
set -euo pipefail
main() {
  local root=/opt/portfolio vm=/opt/portfolio/infra/vm
  mkdir -p "$root/apps" "$root/status"
  install -d -m 700 "$root/secrets" "$root/ssh"

  if [ ! -x "$root/venv/bin/python" ] || ! "$root/venv/bin/python" -c 'import oci' 2>/dev/null; then
    python3 -m venv "$root/venv"
    "$root/venv/bin/pip" install -q 'oci>=2.140,<3'
  fi

  # Read-only GitHub deploy key for the private notes repo. Only the public half is shown.
  if [ ! -f "$root/ssh/notes" ]; then
    ssh-keygen -q -t ed25519 -N '' -C portfolio-server -f "$root/ssh/notes"
  fi
  install -m 644 "$root/ssh/notes.pub" "$root/status/deploy-key.txt"

  install -m 644 "$vm"/systemd/* /etc/systemd/system/
  systemctl daemon-reload
  systemctl enable --now docker portfolio-guard.service
  systemctl enable --now portfolio-sync.timer portfolio-status.timer portfolio-backup.timer
}
main "$@"
exit
