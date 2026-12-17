#!/usr/bin/env bash
# Checks the end of support of the database versions (scripts/db-versions.sh) against
# endoflife.date. Prints a Markdown report of all versions whose support has ended or ends
# within EOL_WARN_DAYS (default 90), or that endoflife.date does not know.
# Exit code: 0 nothing to report, 1 report printed, 2 error.
# Runs monthly in .github/workflows/eol.yaml, which keeps an issue up to date with the report.
set -euo pipefail

cd "$(dirname "$0")/.."

warn_days=${EOL_WARN_DAYS:-90}
# Absolute links, the report ends up in an issue
repo_url=${GITHUB_SERVER_URL:-https://github.com}/${GITHUB_REPOSITORY:-mg500/homelab}
today=$(date -u +%F)
limit=$(date -u -d "+${warn_days} days" +%F 2>/dev/null || date -u -v+"${warn_days}"d +%F)

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

rows=$(scripts/db-versions.sh)
findings=()

while IFS=$'\t' read -r name product ver stacks; do
  cache="$tmp/$product.json"
  if [[ ! -f "$cache" ]]; then
    curl -fsS --max-time 30 "https://endoflife.date/api/${product}.json" -o "$cache" ||
      { echo "Error: endoflife.date did not answer for $product" >&2; exit 2; }
  fi
  # Exact cycle (16, 7.2), otherwise the newest cycle of a floating major tag (valkey:9 → 9.x)
  eol=$(jq -r --arg v "$ver" '
    (map(select(.cycle == $v)) + map(select(.cycle | startswith($v + "."))))[0].eol // "unknown"' "$cache")
  case "$eol" in
    false) continue ;;
    true) status="ended" ;;
    unknown) status="unknown to endoflife.date" ;;
    *)
      if [[ "$eol" < "$today" || "$eol" == "$today" ]]; then
        status="ended $eol"
      elif [[ "$eol" < "$limit" ]]; then
        status="ends $eol"
      else
        continue
      fi
      ;;
  esac
  findings+=("| $name | $stacks | $status |")
done < <(awk -F'\t' '
    $1 != prev { if (NR > 1) print prev "\t" p "\t" v "\t" list; prev = $1; p = $2; v = $3; list = "`" $4 "`"; next }
    { list = list ", `" $4 "`" }
    END { if (NR > 0) print prev "\t" p "\t" v "\t" list }' <<<"$rows")

[[ ${#findings[@]} -eq 0 ]] && { echo "No database support ends within ${warn_days} days"; exit 0; }

cat <<EOF
Database versions whose support has ended or ends within ${warn_days} days (as of ${today}, source [endoflife.date](https://endoflife.date)).
Upgrade per [ADR 0011](${repo_url}/blob/main/docs/adr/0011-application-dictates-database-version.md): the application dictates the version.

| Database | Stacks | Support |
|---|---|---|
EOF
printf '%s\n' "${findings[@]}"
exit 1
