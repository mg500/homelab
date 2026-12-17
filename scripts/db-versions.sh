#!/usr/bin/env bash
# Lists the database images of all stacks, one line per image (tab-separated):
#   name          product (endoflife.date)  version  stack
#   Postgres 16   postgresql                16       authentik
# Version = image tag up to the first "-" (16-alpine → 16, 7.4-alpine → 7.4).
# Used by gen-docs.sh (table) and check-eol.sh (end of support).
set -euo pipefail

cd "$(dirname "$0")/.."

for f in stacks/*/compose.yaml; do
  stack=$(basename "$(dirname "$f")")
  while IFS= read -r ref; do
    repo=${ref%:*}
    ver=${ref##*:}
    ver=${ver%%-*}
    case "$repo" in
      */immich-app/postgres) name="Postgres $ver (Immich's image)" product=postgresql ;;
      postgis/postgis) name="Postgres $ver (PostGIS)" product=postgresql ;;
      postgres | */postgres) name="Postgres $ver" product=postgresql ;;
      redis | */redis) name="Redis $ver" product=redis ;;
      valkey/valkey | */valkey/valkey) name="Valkey $ver" product=valkey ;;
      mongo | */mongo) name="MongoDB $ver" product=mongodb ;;
      mariadb | */mariadb) name="MariaDB $ver" product=mariadb ;;
      mysql | */mysql) name="MySQL $ver" product=mysql ;;
      *) continue ;;
    esac
    printf '%s\t%s\t%s\t%s\n' "$name" "$product" "$ver" "$stack"
  done < <(sed -nE "s/^[[:space:]]*image:[[:space:]]*['\"]?([^'\" @#]+).*/\1/p" "$f")
done | sort -t$'\t' -k1,1V -k4,4 -u
