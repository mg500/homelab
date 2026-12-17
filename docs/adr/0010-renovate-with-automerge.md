# 0010. Renovate with automerge for minor, patch and digests

Status: accepted (2026-12-04), for Ansible and OpenTofu superseded by [0016](0016-automerge-for-ansible-and-opentofu.md)

## Context

All images have fixed tags. Manual updates pile up, and an outdated public service is the bigger risk compared to an update that goes wrong. Majors often need a migration: the update of CyberChef to v11 changed the port inside the container, and the service was unreachable afterwards.

The VMs are backed up every night ([0007](0007-pbs-for-vm-backups.md)). Deploys happen via Git sync from `main` ([0009](0009-dockhand-for-deploys.md)).

## Decision

Renovate (Mend GitHub App) updates the images, one branch per stack. It merges minor, patch and digests automatically into `main` when CI is green, after a waiting period and only in a window after the nightly backup. By hand: majors, plus minors of 0.x versions and of components whose failure locks everything out (reverse proxy, login, deploy agent, k3s). The exact rules are in [renovate.json5](../../renovate.json5).

## Alternatives

- **Dependabot (previously):** fewer rules for grouping, waiting time and schedules, automerge only via custom workflows.
- **Everything by hand:** updates pile up.
- **Majors automatically too:** migrations go wrong, see CyberChef.
- **Updates on the host** (Watchtower or similar): bypasses Git, no GitOps, no way back via `git revert`.

## Consequences

- Without monitoring with alerts, nobody reports a broken update.
- A `git revert` does not undo a database migration, only the backup helps then.
- The stacks on the NAS are updated automatically too, although the NAS is not in the daily VM backup.
- Major PRs pile up unless reviewed regularly (once a month).
- Revisit if automatic updates repeatedly break something.

## References

- [renovate.json5](../../renovate.json5), [docs/updates-and-deploy.md](../updates-and-deploy.md#renovate)
