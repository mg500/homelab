# 0016. Automerge for Ansible collections and OpenTofu providers too

Status: accepted (2026-12-11)

## Context

According to [0010](0010-renovate-with-automerge.md), updates for Ansible collections and OpenTofu providers are done by hand. They piled up as PRs.

Unlike with the stacks, a merge rolls out nothing here. Ansible and `tofu apply` only run by hand. CI does not check `ansible/` and `tofu/` so far, so a green branch says nothing about the update there.

The only provider is `bpg/proxmox`, version 0.x. Until 1.0 there are no majors, any minor can contain breaking changes.

## Decision

Renovate merges minor and patch of Ansible collections (`ansible-galaxy`) and OpenTofu providers (`terraform`) automatically, as with the stacks. Majors stay manual. k3s (rolled out via Ansible) and `hawser` stay manual.

## Alternatives

- **Keep everything manual:** the PRs pile up without the review adding anything. The check only happens on the next run anyway.
- **Only patches for the provider:** `bpg/proxmox` publishes almost only minors, that would be practically manual.
- **Via the path `ansible/**`:** would include `k3s_version`, a cluster upgrade should not come automatically.

## Consequences

- Breaking changes of the provider reach `main` unchecked. They only show in the next `tofu plan`, possibly several at once. Read the plan before every `apply` and check the release notes since the last run on unexpected changes.
- A playbook run can fail because of a new collection, not the own change.
- Revisit if an automatically merged update breaks a run.

## CI checks Ansible and OpenTofu (addendum 2026-12-13)

CI now checks `ansible-lint` (with `--syntax-check`), `tofu fmt` and `tofu validate`. An update that breaks the syntax is stopped before the merge. Breaking changes that only show at `tofu plan` or in the playbook run remain as above.

## References

- [renovate.json5](../../renovate.json5), [docs/updates-and-deploy.md](../updates-and-deploy.md#renovate)
- Changes [0010](0010-renovate-with-automerge.md) for Ansible and OpenTofu
