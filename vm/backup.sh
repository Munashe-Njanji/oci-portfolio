#!/usr/bin/env bash
# Dumps the notes database and uploads it. The server's permission is add-only.
set -euo pipefail
main() {
  local root=/opt/portfolio file
  if [ -z "$(docker ps -q --filter name='^portfolio-notes-db-1$')" ]; then
    echo "notes database is not running, nothing to back up"
    return 0
  fi
  file=$(mktemp)
  # shellcheck disable=SC2064
  trap "rm -f '$file'" EXIT
  docker exec portfolio-notes-db-1 pg_dump -U notes -d notes -Fc > "$file"
  docker exec -i portfolio-notes-db-1 pg_restore --list < "$file" > /dev/null
  "$root/venv/bin/python" "$root/infra/vm/cloud.py" upload "$file" "notes/$(date -u +%Y/%m/%d-%H%M%S).dump"
}
main "$@"
exit
