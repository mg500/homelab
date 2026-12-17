#!/usr/bin/env bash
# Checks the table in stacks/README.md against the stacks:
#   1. Every stack folder is in the table, every entry has a folder.
#   2. Host in the table = host from the header line of compose.yaml ("# <host>[, <host>]: purpose").
#   3. "Public" (✓) if and only if the stack uses or defines the entrypoint `public`.
set -euo pipefail

cd "$(dirname "$0")/.."

readme=stacks/README.md
errors=0
fail() {
  errors=$((errors + 1))
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
    echo "::error file=$1::$2"
  else
    echo "  ERROR $1: $2"
  fi
}

# Make hosts comparable: "both VMs" = both Docker VMs, sorted, comma-separated
norm_hosts() {
  sed -E 's/both VMs/docker-ext, docker-int/' <<<"$1" | tr ',' '\n' | sed -E 's/^[[:space:]]+//; s/[[:space:]]+$//' |
    sed '/^$/d' | sort -u | paste -sd, -
}

# Table rows: stack<TAB>host<TAB>public, rows with several stacks split up
rows=$(awk -F'|' '/^\| `/ {
    n = split($2, names, ",")
    for (i = 1; i <= n; i++) {
      name = names[i]; gsub(/[` ]/, "", name)
      host = $3; gsub(/^ +| +$/, "", host)
      pub = ($4 ~ /✓/) ? "yes" : "no"
      print name "\t" host "\t" pub
    }
  }' "$readme")

listed=$(cut -f1 <<<"$rows" | sort)
existing=$(for f in stacks/*/compose.yaml; do basename "$(dirname "$f")"; done | sort)

while IFS= read -r s; do
  [[ -n "$s" ]] && fail "$readme" "Stack '$s' is missing from the table"
done < <(comm -13 <(echo "$listed") <(echo "$existing"))
while IFS= read -r s; do
  [[ -n "$s" ]] && fail "$readme" "Stack '$s' is in the table, but stacks/$s/compose.yaml does not exist"
done < <(comm -23 <(echo "$listed") <(echo "$existing"))

while IFS=$'\t' read -r stack host pub; do
  file="stacks/$stack/compose.yaml"
  [[ -f "$file" ]] || continue

  header=$(head -1 "$file")
  if [[ ! "$header" =~ ^#\ ([^:]+): ]]; then
    fail "$file" "Header line '# <host>: purpose' is missing"
    continue
  fi
  want=$(norm_hosts "${BASH_REMATCH[1]}")
  have=$(norm_hosts "$host")
  [[ "$want" == "$have" ]] || fail "$readme" "Stack '$stack': host '$host' in the table, '${BASH_REMATCH[1]}' in $file"

  is_pub=no
  # Routers with entrypoint public (labels, file provider) or Traefik itself, which defines it
  grep -rqE 'entrypoints.*public|entryPoints:.*public|--entryPoints\.public\.' "stacks/$stack" && is_pub=yes
  [[ "$pub" == "$is_pub" ]] || fail "$readme" "Stack '$stack': public '$pub' in the table, '$is_pub' by entrypoint"
done <<<"$rows"

if [[ $errors -gt 0 ]]; then
  echo "$errors error(s)"
  exit 1
fi
echo "Stack overview ok"
