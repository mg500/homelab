#!/usr/bin/env bash
# Sets the Git sync schedule for all Git stacks in Dockhand. Dockhand has no global
# setting for it. Only the schedule changes: no deploy, no variables.
#
# Hourly from 04:00 to 23:00, so not during the VM backup (PBS, 03:00).
# Each stack gets a different minute, because Dockhand clones the repo separately per stack.
#
# Stacks with sync turned off stay off unless named explicitly: a sync with changes
# also starts stopped stacks. The hours apply in the time zone set on the environment
# in Dockhand (default UTC).
#
# Usage:
#   export DOCKHAND_URL=https://dockhand.<domain>
#   scripts/dockhand-sync-schedule.sh             # only shows what would change
#   scripts/dockhand-sync-schedule.sh --apply     # sets the schedule
#   scripts/dockhand-sync-schedule.sh --apply cyberchef bentopdf   # only these stacks
#   DOCKHAND_ENV=2 scripts/dockhand-sync-schedule.sh               # only one environment (number from the preview)
# The script prompts for the API token (create it in your Dockhand profile), or set DOCKHAND_TOKEN.
set -euo pipefail

HOURS="4-23"
: "${DOCKHAND_URL:?DOCKHAND_URL is missing, e.g. https://dockhand.<domain>}"

apply=false
if [[ "${1:-}" == "--apply" ]]; then apply=true; shift; fi
only=" $* "

token=${DOCKHAND_TOKEN:-}
if [[ -z "$token" ]]; then
  read -rsp "Dockhand API token: " token
  echo
fi

# Token via a config file (pipe), so it does not show up in the process list
api() {
  curl -fsS --max-time 30 --config <(printf 'header = "Authorization: Bearer %s"\n' "$token") \
    -H "Content-Type: application/json" "$@"
}

# Only the fields needed, the response also contains webhook secrets
stacks=$(api "${DOCKHAND_URL%/}/api/git/stacks" |
  jq -r 'sort_by(.stackName, .id)[] | [.id, .stackName, (.environmentId // 0), (.autoUpdate | tostring), (.autoUpdateCron // "-")] | @tsv')
[[ -n "$stacks" ]] || { echo "No Git stacks found"; exit 1; }

count=$(wc -l <<<"$stacks")
i=0
failed=0
while IFS=$'\t' read -r id name env auto cron; do
  # Spread evenly over the hour, by position in the sorted list
  minute=$((i * 60 / count))
  i=$((i + 1))
  [[ "$only" =~ ^\ +$ || "$only" == *" $name "* ]] || continue
  [[ -z "${DOCKHAND_ENV:-}" || "$env" == "$DOCKHAND_ENV" ]] || continue
  label=$(printf '%-18s env %-3s' "$name" "$env")
  if [[ "$auto" != "true" && "$only" =~ ^\ +$ ]]; then
    printf '  off      %s stays off\n' "$label"
    continue
  fi

  new="$minute $HOURS * * *"
  if [[ "$auto" == "true" && "$cron" == "$new" ]]; then
    printf '  ok       %s %s\n' "$label" "$cron"
    continue
  fi
  [[ "$auto" == "true" ]] || cron="off"
  if ! $apply; then
    printf '  change   %s %s → %s\n' "$label" "$cron" "$new"
    continue
  fi
  body=$(jq -nc --arg cron "$new" '{autoUpdate: true, autoUpdateSchedule: "custom", autoUpdateCron: $cron}')
  if api -X PUT -d "$body" -o /dev/null "${DOCKHAND_URL%/}/api/git/stacks/$id"; then
    printf '  set      %s %s → %s\n' "$label" "$cron" "$new"
  else
    printf '  ERROR    %s\n' "$label"
    failed=$((failed + 1))
  fi
done <<<"$stacks"

$apply || echo "Preview only, run with --apply to set"
exit $((failed > 0))
