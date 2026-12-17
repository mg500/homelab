# OpenTofu

Creates the VMs on the Proxmox node: Debian 13 from the cloud image, data disk for `DATA_ROOT`, static IP and user with SSH key via Cloud-Init. [Ansible](../ansible/README.md) does the rest.

| VM | VLAN | Start | Purpose |
|---|---|---|---|
| `docker-int` | 21 | 1. | Internal services, DNS, Tailscale, NFS via a separate NIC ([ADR 0006](../docs/adr/0006-nfs-via-separate-nic-in-lan.md)) |
| `docker-ext` | 20 | 2. | Public services, iGPU ([ADR 0012](../docs/adr/0012-igpu-on-docker-ext.md)) |
| `k8s-int` | 21 | 3. | k3s ([ADR 0015](../docs/adr/0015-hybrid-k3s-for-internal-services.md)) |

Values in `terraform.tfvars` (private, via `link.sh`), template: [terraform.tfvars.example](terraform.tfvars.example).

## Workflow

Credentials come from Bitwarden, the state is stored encrypted in the private repo, Ansible finishes each VM:

```mermaid
flowchart LR
    bw["Bitwarden<br/>API token, state passphrase,<br/>SSH agent"] --> env["source env.sh"]
    env --> apply["tofu plan / apply"]
    apply --> vm["VM with Cloud-Init"]
    vm --> ansible["Ansible site.yml<br/>(guest agent)"]
    ansible --> agent["guest_agent = true<br/>tofu apply"]
    apply <-. "encrypted" .-> state[("State<br/>homelab-private/tofu/")]
```

```sh
cd tofu
source env.sh    # token, state passphrase, SSH agent from Bitwarden
tofu plan
tofu apply
```

- **Once:** node per [docs/proxmox-bootstrap.md](../docs/proxmox-bootstrap.md), then `mise install` (tofu, see [Checks](../README.md#checks)), `brew install bitwarden-cli`, `bw login`, `tofu init`.
- **Bitwarden:** `proxmox-tofu-token-<node>` (other node: `PVE_TOKEN_ITEM=<name>`), `tofu-state-passphrase`. The SSH agent only runs while the desktop app is open.
- **New VM:** entry in `vms`, `apply`, add to the inventory, Ansible. Only then `guest_agent = true`, otherwise `apply` waits for the agent until the timeout.
- **Rebuild a VM:** `tofu destroy -target='proxmox_virtual_environment_vm.vm["docker-int"]'`, then `apply`.

## State

Encrypted with [OpenTofu state encryption](https://opentofu.org/docs/language/state/encryption/) (PBKDF2, AES-GCM) in the private repo: backed up and versioned, without a separate backend. Commit it there after `apply`. Unreadable without the passphrase.
