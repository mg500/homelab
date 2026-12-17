# 0009. Dockhand for deploys

Status: accepted (2026-12-04)

## Context

The stacks should be deployed from the Git repo (GitOps), with little manual work. Manual intervention should still be possible, such as restarting a stack or syncing it immediately. There are three hosts: the NAS and two Docker VMs. The stacks' variables come from Infisical ([0003](0003-infisical-for-secrets.md)).

Portainer CE was used before. There, GitOps updates (polling, webhook) are only included in the Business Edition.

## Decision

Dockhand on the NAS manages all hosts, the Docker VMs via the agent Hawser in edge mode. Every stack is a Git stack with scheduled Git sync. We stay with Dockhand because it has proven itself: a good mix of GitOps and occasional manual intervention.

## Alternatives

- **Portainer CE:** GitOps only in the Business Edition.
- **doco-cd:** was the favorite for pure GitOps (configuration in the repo, Infisical built in), but has no UI for intervention. Switching away from a tool that works well is not worth it.
- **Komodo:** UI and its own configuration in Git (resource sync), GPL. But needs Core, Periphery and a database, external secrets only via a command before the deploy.

## Consequences

- After a push nothing happens until the next sync. If it is urgent, sync manually. A webhook would be faster, but Dockhand would have to be reachable from the internet, and it has practically root on all hosts.
- Dockhand's configuration (stacks, variables, providers) lives only in its database, not in Git. It must be in the backup.
- Dockhand deliberately does not write secrets to disk. If a stack is recreated outside Dockhand, the variables are missing.
- Young project, essentially one developer, license BSL 1.1 (free for homelabs).
- Dockhand does not deploy itself, updates on the NAS by hand.
- A switch is not ruled out in the long run. Revisit if the license or development changes, the risks above materialize, or production moves to Kubernetes ([0014](0014-compose-stays-k3s-as-lab.md)).

## References

- [docs/updates-and-deploy.md](../updates-and-deploy.md#deploy-with-dockhand): operation, schedule, Hawser
- [Dockhand manual](https://dockhand.pro/manual/), [Issue #793: secrets after Docker restart](https://github.com/Finsys/dockhand/issues/793)
- [Komodo docs: Docker Compose](https://komo.do/docs/deploy/compose)
