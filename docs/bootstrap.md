# Bootstrap

Order from an empty Proxmox node and NAS to running stacks.

| # | Step | Details |
|---|---|---|
| 1 | Clone both repos side by side, run `link.sh` in the private one | [Public and private](../README.md#public-and-private) |
| 2 | Proxmox: VLAN-aware bridge, API token for OpenTofu | [Proxmox](proxmox-bootstrap.md) |
| 3 | NAS: Infisical and Dockhand, secrets from Bitwarden | [Deploy](updates-and-deploy.md) |
| 4 | Create VMs: OpenTofu with Cloud-Init | [OpenTofu](../tofu/README.md) |
| 5 | Set up VMs: Ansible `site.yml` (with Hawser token from 3) or `k8s.yml` (k3s and ArgoCD) | [Ansible](../ansible/README.md) |
| 6 | `guest_agent = true`, `tofu apply` again | [OpenTofu](../tofu/README.md) |
| 7 | Docker hosts: Dockhand deploys the stacks, Traefik first | [Deploy](updates-and-deploy.md) |
| 8 | `k8s-int`: ArgoCD deploys everything in `k8s/` | [Kubernetes](../k8s/README.md) |
| 9 | Backups with PBS, datastore on the NAS | [PBS](proxmox-backup.md) |

1–3 in any order.
