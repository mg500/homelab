#!/usr/bin/env bash
# Checks all stacks (stacks/<name>/compose.yaml):
#   1. `docker compose config`: syntax, schema, required variables. Empty values from the
#      .env.example are replaced with placeholders. If a required variable is missing there,
#      the check fails, so the .env.example is always complete.
#   2. Every image has a fixed tag (no latest/edge/…, no missing tag).
#      Exception only with the comment `# tag-check: ignore <reason>` on the image line.
#   3. Every service has a healthcheck (its own or from the image).
#      Exception with `# healthcheck: none <reason>` on the image line.
#   4. Services with `traefik.enable` are on the external network `proxy`.
#   5. Only routers from scripts/public-routers.txt use the entrypoint `public`
#      (labels and Traefik's file provider), so no service becomes public by accident.
#
# Usage: scripts/validate-compose.sh [name ...]   (no arguments: all stacks)
set -euo pipefail

cd "$(dirname "$0")/.."

# Once at the start instead of one error per stack
for cmd in docker jq; do
  command -v "$cmd" >/dev/null || { echo "Error: $cmd is missing" >&2; exit 2; }
done
docker compose version >/dev/null 2>&1 || { echo "Error: docker compose (plugin) is missing" >&2; exit 2; }

PLACEHOLDER="/ci-placeholder"
# Tags that change without the compose file changing
FLOATING_TAGS='^(latest|edge|main|master|nightly|stable|dev|develop|release|beta)$'
# Images with their own HEALTHCHECK in the Dockerfile, no healthcheck needed in the compose file
# (checked with `docker inspect --format '{{json .Config.Healthcheck}}' <image>`).
# The compose file then has `healthcheck: disable: false` as a hint.
BUILTIN_HEALTHCHECK='^(ghcr\.io/immich-app/(immich-server|immich-machine-learning|postgres)|ghcr\.io/mg500/kennste|fnsys/dockhand|ghcr\.io/finsys/hawser|ghcr\.io/gethomepage/homepage|ghcr\.io/paperless-ngx/paperless-ngx|louislam/uptime-kuma):'

# Routers allowed to be public (without comments and empty lines)
PUBLIC_ROUTERS=$(sed -E 's/#.*//; s/[[:space:]]+//g; /^$/d' scripts/public-routers.txt)

errors=0
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

# GitHub annotation in the PR, a plain error message locally
fail() {
  local file=$1 line=$2 msg=$3
  errors=$((errors + 1))
  if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
    echo "::error file=${file},line=${line}::${msg}"
  else
    echo "  ERROR ${file}:${line}: ${msg}"
  fi
}

if [[ $# -gt 0 ]]; then
  stacks=("$@")
else
  stacks=()
  for f in stacks/*/compose.yaml; do f=${f#stacks/}; stacks+=("${f%/compose.yaml}"); done
fi

for stack in "${stacks[@]}"; do
  dir="stacks/$stack"
  file="$dir/compose.yaml"
  echo "== $stack"

  # 1. Resolve the compose configuration with placeholders
  envfile="$tmp/${stack//\//_}.env"
  : >"$envfile"
  if [[ -f "$dir/.env.example" ]]; then
    sed -E "s/^([A-Za-z_][A-Za-z0-9_]*)=(''|\"\")?$/\1=${PLACEHOLDER//\//\\/}/" "$dir/.env.example" >"$envfile"
  fi
  if ! out=$(docker compose --project-directory "$dir" -f "$file" --env-file "$envfile" config --format json 2>&1); then
    fail "$file" 1 "docker compose config: ${out//$'\n'/ }"
    continue
  fi
  echo "$out" >"$tmp/${stack//\//_}.json"

  # 2. and 3. check each image line (line number for the annotation)
  while IFS=: read -r lineno line; do
    image=$(sed -E "s/^[[:space:]]*image:[[:space:]]*//; s/[[:space:]]+#.*$//; s/^['\"]//; s/['\"]$//" <<<"$line")
    ref=${image%%@*}
    tag=${ref##*:}
    # No ":" or the part after the last ":" is a path (registry with port)
    [[ "$ref" != *:* || "$tag" == */* ]] && tag=""

    if [[ "$line" != *"# tag-check: ignore"* ]]; then
      if [[ -z "$tag" ]]; then
        fail "$file" "$lineno" "Image without a tag: $image"
      elif [[ "$tag" =~ $FLOATING_TAGS && "$image" != *@sha256:* ]]; then
        fail "$file" "$lineno" "Floating tag '$tag' without a digest: $image"
      fi
    fi
  done < <(grep -nE '^[[:space:]]*image:' "$file")

  while IFS=$'\t' read -r service image has_hc; do
    [[ "$has_hc" == "true" ]] && continue
    [[ "$image" =~ $BUILTIN_HEALTHCHECK ]] && continue
    # Lines with exactly this image (line number, image, rest of the line)
    lines=$(grep -nE '^[[:space:]]*image:' "$file" |
      sed -E "s/^([0-9]+):[[:space:]]*image:[[:space:]]*['\"]?([^'\" ]+)['\"]?(.*)$/\1 \2 \3/" |
      awk -v img="$image" '$2 == img')
    grep -q "# healthcheck: none" <<<"$lines" && continue
    lineno=$(head -1 <<<"$lines" | cut -d' ' -f1)
    fail "$file" "${lineno:-1}" "Service '$service' has no healthcheck"
  done < <(jq -r '.services | to_entries[] |
      [.key, .value.image, ((.value.healthcheck // {}) | has("test"))] | @tsv' "$tmp/${stack//\//_}.json")

  # 4. Services behind Traefik are on the external network "proxy", otherwise Traefik cannot reach them
  while IFS= read -r service; do
    lineno=$(grep -nE "^  ${service}:" "$file" | head -1 | cut -d: -f1)
    fail "$file" "${lineno:-1}" "Service '$service' has traefik.enable but is not on the external network 'proxy'"
  done < <(jq -r '. as $c | .services | to_entries[] |
      select(.value.labels["traefik.enable"] == "true") |
      select(((.value.networks // {}) | has("proxy") | not) or ($c.networks.proxy.external != true)) | .key' \
      "$tmp/${stack//\//_}.json")

  # 5. Entrypoint "public" only for allowed routers: labels from the resolved configuration,
  #    file provider (entryPoints: [..., public]) from the file, the router is the key above it
  while IFS= read -r router; do
    grep -qxF "$router" <<<"$PUBLIC_ROUTERS" && continue
    lineno=$(grep -nE "routers\.${router}\.entrypoints|^[[:space:]]+${router}:[[:space:]]*$" "$file" | head -1 | cut -d: -f1)
    fail "$file" "${lineno:-1}" "Router '$router' uses the entrypoint 'public' but is not in scripts/public-routers.txt"
  done < <({
    jq -r '.services[].labels // {} | to_entries[] |
      select(.key | test("^traefik\\.http\\.routers\\.[^.]+\\.entrypoints$")) |
      select(.value | split(",") | map(gsub("\\s"; "")) | index("public")) |
      .key | split(".")[3]' "$tmp/${stack//\//_}.json"
    awk '/^[[:space:]]+[A-Za-z0-9_-]+:[[:space:]]*$/ { key = $1; sub(/:$/, "", key) }
      /entryPoints:/ && /public/ { print key }' "$file"
  } | sort -u)
done

echo
if [[ $errors -gt 0 ]]; then
  echo "$errors error(s)"
  exit 1
fi
echo "All stacks ok"
