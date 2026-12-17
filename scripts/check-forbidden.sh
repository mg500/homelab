#!/usr/bin/env bash
# Searches for patterns that do not belong in the repo (own domain, public IP, …).
# The patterns themselves are deliberately not in the repo:
#   - locally in .forbidden-patterns (listed in .gitignore), one pattern per line
#   - in CI in the repository secret FORBIDDEN_PATTERNS (same format)
# Patterns are extended regular expressions (grep -E), case-insensitive.
# gitleaks additionally detects common DynDNS domains (.gitleaks.toml).
#
# Usage: scripts/check-forbidden.sh [file ...]   (no arguments: all tracked files)
set -euo pipefail

cd "$(dirname "$0")/.."

patterns=${FORBIDDEN_PATTERNS:-}
if [[ -z "$patterns" && -f .forbidden-patterns ]]; then
  patterns=$(cat .forbidden-patterns)
fi
# Remove empty lines and comments
patterns=$(grep -vE '^[[:space:]]*(#|$)' <<<"$patterns" || true)

if [[ -z "$patterns" ]]; then
  echo "No patterns set (FORBIDDEN_PATTERNS or .forbidden-patterns), check skipped"
  exit 0
fi

if [[ $# -gt 0 ]]; then
  files=("$@")
else
  files=()
  # Existing files only: git ls-files also lists deleted, uncommitted ones
  while IFS= read -r f; do [[ -f "$f" ]] && files+=("$f"); done < <(git ls-files)
fi
[[ ${#files[@]} -eq 0 ]] && exit 0

# grep: 0 match, 1 no match, 2 error. An error (e.g. an invalid regex in a pattern)
# must not silently disable the check.
rc=0
raw=$(grep -nHiIE -f <(echo "$patterns") -- "${files[@]}") || rc=$?
if [[ $rc -ge 2 ]]; then
  echo "Error: grep failed (invalid pattern or unreadable file), check incomplete" >&2
  exit 2
fi
# Skip the pattern file itself and this script
if [[ $rc -eq 0 ]] && matches=$(grep -vE '^(\.forbidden-patterns|scripts/check-forbidden\.sh):' <<<"$raw"); then
  echo "Forbidden patterns found:"
  while IFS=: read -r file line _; do
    if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
      echo "::error file=${file},line=${line}::Forbidden pattern (see FORBIDDEN_PATTERNS)"
    else
      echo "  ${file}:${line}"
    fi
  done <<<"$matches"
  exit 1
fi
echo "No forbidden patterns found"
