# 0017. mise for the versions of tofu, Ansible and pre-commit

Status: accepted (2026-12-17)

## Context

- The hook versions are in `.pre-commit-config.yaml`, pre-commit installs them itself, the same locally and in CI.
- Without a fixed version were:

| Tool | Local | CI |
|---|---|---|
| tofu (hooks `tofu-fmt`, `tofu-validate`, `apply`) | brew | `setup-opentofu` |
| pre-commit | brew | own `requirements-ci.txt` |
| ansible-core (playbook runs) | pipx | not needed |

- `tofu apply` and the playbooks run on the Mac: SSH agent of the Bitwarden desktop app, symlinks into the private repo, access to VLAN 20 and 21.
- ansible-core 2.20 does not run on Python 3.15, brew's default.

## Decision

[mise](https://mise.jdx.dev/) pins the versions of tofu, ansible-core and pre-commit in [`mise.toml`](../../mise.toml). The same file applies locally and in CI (`jdx/mise-action`), Renovate maintains it. mise installs ansible-core via uv with a pinned Python version.

## Alternatives

| | Why not |
|---|---|
| Dev Container | SSH agent, symlinks and network access would have to be passed into the container. Versions would also be in the image. |
| Python venv | Only for Python tools (Ansible, pre-commit), tofu would remain open. |
| asdf | Like mise, but slower and fewer backends. mise reads `.tool-versions` if needed. |
| Nix, devbox | Too much effort for three tools. |
| Brewfile | No pinned versions, not usable in CI (Linux). |

## Consequences

- tofu and Ansible run in pinned versions locally. tofu is the same version CI checks with.
- `setup-opentofu` and `.github/requirements-ci.txt` are dropped.
- mise must be installed on the Mac and activated in the shell, each new `mise.toml` approved once with `mise trust`.
- Renovate does not maintain the Python version for ansible-core. On a major of ansible-core, check whether a newer Python version works.
- `ansible-lint` stays a pre-commit hook with its own environment, its ansible-core version may differ from the one in `mise.toml`.
- Bitwarden CLI and Docker stay outside mise.
- Revisit when the repo is worked on from a second machine or by more people (then weigh Dev Container again).

## References

- [`mise.toml`](../../mise.toml), [CI](../../.github/workflows/ci.yaml), [Checks](../../README.md#checks), [Ansible setup](../../ansible/README.md#setup)
