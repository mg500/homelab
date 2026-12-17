#!/usr/bin/env bash
# Checks the messages of all commits in a range against Conventional Commits, using the
# same pre-commit hook as locally (types and version in .pre-commit-config.yaml).
# Merge commits are skipped.
#
# Usage: scripts/check-commits.sh <range>   e.g. origin/main..HEAD
set -euo pipefail

cd "$(dirname "$0")/.."

range=${1:?range missing, e.g. origin/main..HEAD}
msg=$(mktemp)
trap 'rm -f "$msg"' EXIT

errors=0
while IFS= read -r sha; do
  git log -1 --format=%B "$sha" >"$msg"
  if ! pre-commit run conventional-pre-commit --hook-stage commit-msg --commit-msg-filename "$msg" >/dev/null; then
    errors=$((errors + 1))
    subject=$(head -1 "$msg")
    if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
      echo "::error::Commit ${sha:0:7} is not a conventional commit: $subject"
    else
      echo "  ERROR ${sha:0:7}: $subject"
    fi
  fi
done < <(git rev-list --no-merges "$range")

if [[ $errors -gt 0 ]]; then
  echo "$errors commit(s) not conventional, format: type(scope)!: summary"
  exit 1
fi
echo "Commit messages ok"
