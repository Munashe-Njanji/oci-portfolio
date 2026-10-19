#!/usr/bin/env bash
# Checks each app through its public HTTPS name and writes status.json for the site.
set -euo pipefail
main() {
  local root=/opt/portfolio domain
  domain=$(sed -n 's/^BASE_DOMAIN=//p' "$root/secrets/env")

  check() { # host, path
    if curl -fsS -o /dev/null -m 10 --resolve "$1:443:127.0.0.1" "https://$1$2" 2>/dev/null; then echo up; else echo down; fi
  }
  commit() { git -C "$root/apps/$1" rev-parse --short HEAD 2>/dev/null || true; }

  local proxy notes=pending
  proxy=$(check "proxy.$domain" /__proxy/health)
  [ -d "$root/apps/notes/.git" ] && notes=$(check "notes.$domain" /api/v1/health)

  jq -n --arg t "$(date -u +%FT%TZ)" --arg d "$domain" \
    --arg ps "$proxy" --arg pc "$(commit caching-proxy)" \
    --arg ns "$notes" --arg nc "$(commit notes)" \
    '{checked: $t, services: [
       {id: "proxy", status: $ps, commit: $pc, url: "https://proxy.\($d)/products/1"},
       {id: "notes", status: $ns, commit: $nc, url: "https://notes.\($d)"}]}' \
    > "$root/status/status.json.new"
  chmod 644 "$root/status/status.json.new"
  mv "$root/status/status.json.new" "$root/status/status.json"
}
main "$@"
exit
