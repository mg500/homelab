# 0002. Public repo, private parts in homelab-private

Status: accepted (2026-11-08)

## Context

The homelab repo should show publicly how the homelab is built. The old repos contained secrets, internal addresses, host names and the domain in their history. Some files fundamentally do not belong in public: inventories with addresses, values for OpenTofu, open items with security details.

## Decision

A new public repo with a fresh history, the old repos stay private as an archive. Private values live in the repo `homelab-private` next to it, `link.sh` links them in as symlinks. CI checks with gitleaks and `FORBIDDEN_PATTERNS` (domain, addresses). All secrets that were ever in a repo are rotated.

## Alternatives

- **Keep it private:** nothing to show.
- **Clean the old repo with `git filter-repo`:** keeps the history, but it is easy to miss something, and what was public once cannot be taken back.

## Consequences

- Stacks and docs work with variables instead of values (`DOMAIN`, `DATA_ROOT` from Infisical, [0003](0003-infisical-for-secrets.md)).
- Clone two repos side by side, run `link.sh` after a fresh clone.
- ADRs and docs without vulnerabilities, firewall details, addresses, domains and user names ([0001](0001-decisions-as-adrs.md)). CI finds domains and addresses, but not vulnerabilities in prose.
- The history before 2026-11-08 only exists in the private archives.

## Residual risk: names of the public subdomains (addendum 2026-12-13)

The subdomains of the public services are deliberately in the repo, in the routers' host rules and in [scripts/public-routers.txt](../../scripts/public-routers.txt). Anyone who knows the domain thus sees the complete external attack surface.

We accept that:

- The names are short and obvious and are in the usual word lists for subdomain scans. Anyone who knows the domain finds them without the repo too. The wildcard certificate only keeps them out of the CT logs.
- The domain itself stays secret. It is not in the repo (CI with `FORBIDDEN_PATTERNS`) and not in issues, commits or public profiles.
- Security does not rely on unknown names. The allowlist in CI determines what is public. In front of it are CrowdSec on the entrypoint `public` and Authentik for services without their own login, and Renovate keeps the images up to date.
- Hosts via variables (`${IMMICH_HOST}` etc.) would cost one variable per service in Infisical and make the repo harder to read, without really hiding the names.

Revisit if the domain gets publicly linked to the repo or the operator's name, or if a service without a login in front is to become public.

## Addendum 2026-12-17: history restarted

Early commits of this repo contained details that are private according to [0001](0001-decisions-as-adrs.md). Before switching to public, the history therefore started over once more with a single commit, in a newly created repo: the refs of old PRs point to the old history and cannot be deleted. The old repo is kept private as an archive. Since then gitleaks checks the whole history in CI.

## References

- [README.md](../../README.md), `README.md` in the private repo (`link.sh`)
- [scripts/check-forbidden.sh](../../scripts/check-forbidden.sh)
