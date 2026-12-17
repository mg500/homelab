# 0003. Infisical for secrets

Status: accepted (2026-11-08)

## Context

The repo is to become public ([0002](0002-public-repo.md)), secrets must not go into it. Paths, host names and the domain should not be in the repo either. Dockhand needs each stack's variables at deploy time ([0009](0009-dockhand-for-deploys.md)). The secret store must not run on the hosts it supplies, otherwise nothing comes back up after an outage.

## Decision

Infisical runs self-hosted on the NAS and holds all variables of the stacks, including non-secret ones (`DATA_ROOT`, `DOMAIN` etc.), one folder per stack. Dockhand fetches them at deploy time via its secret provider with a read-only machine identity. The secrets are managed in Infisical's UI. Infisical's own secrets are in Bitwarden Secrets Manager.

## Alternatives

- **Variables directly in Dockhand:** simple, but only in Dockhand's database and tied to Dockhand.
- **SOPS with age in the repo:** GitOps, but too inflexible. Every change is a commit, keys have to be distributed, there is no UI. For secrets, a UI for managing them is better.

## Consequences

- A reasonably professional tool with UI, folders, environments and access via machine identity, which other clients can use as well.
- If the NAS or Infisical is unreachable, all containers keep running, but no stack can be redeployed.
- Infisical cannot manage its own secrets. The bootstrap secrets must also be in the password manager. Without Infisical's key, a backup of its database is worthless.
- Infisical is only reachable in the LAN.
- Revisit when moving to Kubernetes. The External Secrets Operator can keep using Infisical.

## References

- [docs/updates-and-deploy.md](../updates-and-deploy.md#secrets-with-infisical): structure, conventions
- [Infisical: Docker Compose (self-hosted)](https://infisical.com/docs/self-hosting/deployment-options/docker-compose)
