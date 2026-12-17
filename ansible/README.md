# Ansible

Sets up the VMs from [tofu/](../tofu/README.md). Afterwards Dockhand deploys the stacks via Hawser, PBS handles backups ([docs/proxmox-backup.md](../docs/proxmox-backup.md)).

```mermaid
flowchart LR
    subgraph site["site.yml: docker_host"]
        direction TB
        base["base"] --> swap["swap"] --> storage["storage"] --> nfs["nfs_mounts"] --> docker["docker"] --> hawser["hawser"] --> qs["quicksync<br/>docker-ext only"]
    end
    subgraph k8s["k8s.yml: k8s"]
        direction TB
        kbase["base"] --> kstorage["storage"] --> k3s["k3s"] --> argocd["argocd"]
    end
    hawser -. "edge connection" .-> dockhand["Dockhand<br/>on the NAS"]
```

| Role | What |
|---|---|
| `base` | Packages, time zone, security updates, guest agent, optionally without stub listener (AdGuard) |
| `swap` | Swap file |
| `storage` | Format the data disk (`scsi1`) if empty, mount it as `DATA_ROOT` |
| `nfs_mounts` | NAS shares under `/mnt/syno/<name>` |
| `docker` | Docker CE, log rotation, network `proxy` |
| `hawser` | Agent for Dockhand ([Hawser](#hawser)) |
| `quicksync` | VA-API drivers for the iGPU ([docs/igpu-transcoding.md](../docs/igpu-transcoding.md)) |
| `k3s` | k3s at `k3s_version`, kubeconfig to the Mac ([k3s node](#k3s-node)) |
| `argocd` | Installs ArgoCD once with Helm from the Mac, then ArgoCD takes over ([k8s/](../k8s/README.md)) |

## Setup

Ansible from [`mise.toml`](../mise.toml), setup under [Checks](../README.md#checks).

```sh
cd ansible
ansible-galaxy collection install -r requirements.yml
```

`inventory.ini` comes from the private repo via `link.sh`, template: [inventory.example.ini](inventory.example.ini).

## Run

```sh
ansible-playbook site.yml --check --diff   # dry run
ansible-playbook site.yml
ansible-playbook site.yml --tags docker --limit docker-int
```

Values: `group_vars/<group>/main.yml`, per-host differences in `host_vars/<host>.yml` (shares, QuickSync, AdGuard).

## Hawser

Does not run via Dockhand (it would cut its own connection). The role copies [`stacks/hawser/compose.yaml`](../stacks/hawser/compose.yaml) to the host and starts it.

1. Dockhand → *Environments*: create an environment in edge mode, token into the password manager.
2. Once per host with the token:

   ```sh
   ansible-playbook site.yml --tags hawser --limit docker-ext -e hawser_token=…
   ```

Afterwards the token is only in the `.env` on the host (`0600`). Runs without a token leave it unchanged. New Hawser version (Renovate): `--tags hawser`.

## NFS on the Synology

Per share from `nfs_shares`: NFS permission only for the host's IP, squash "Map all users to admin", security `sys`. Enable NFS v4.1 in the file services.

## k3s node

```sh
ansible-playbook k8s.yml
kubectl get nodes   # KUBECONFIG comes from mise.toml
```

Traefik from k3s is off, PersistentVolumes live on the data disk (`local-path`). The role `argocd` only acts on an empty cluster, later changes go through Git. Update: Renovate raises `k3s_version` (PR by hand), then run the playbook again. One minor version per step only.

## New VM

From `tofu apply` to running stacks:

```mermaid
flowchart LR
    tofu["tofu apply"] --> inv["Inventory<br/>(private)"] --> ssh["ssh: host key"] --> site["site.yml<br/>with hawser_token"] --> reboot["Reboot<br/>(groups, drivers)"] --> dockhand["Dockhand<br/>deploys the stacks"]
```
