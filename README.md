# Homelab

[![CI](https://github.com/mg500/homelab/actions/workflows/ci.yaml/badge.svg)](https://github.com/mg500/homelab/actions/workflows/ci.yaml)

Homelab as code on Proxmox VE and a Synology NAS. OpenTofu creates the VMs, Ansible sets them up, Dockhand deploys the Compose stacks and ArgoCD the Kubernetes part from this repo (GitOps). Renovate keeps the images up to date, CI checks every change.

| What | With | Where |
|---|---|---|
| VMs | OpenTofu with Cloud-Init | [tofu/](tofu/README.md) |
| Host setup | Ansible | [ansible/](ansible/README.md) |
| Services | Compose stacks, GitOps via Dockhand | [stacks/](stacks/README.md), [conventions](stacks/README.md#conventions) |
| Kubernetes | k3s, GitOps via ArgoCD (app of apps) | [k8s/](k8s/README.md) |
| Checks | pre-commit locally and in CI | [Checks](#checks) |
| Decisions | Architecture Decision Records | [docs/adr/](docs/adr/README.md) |
| Bootstrap | Order from an empty node to running stacks | [docs/bootstrap.md](docs/bootstrap.md) |

## Architecture

### Hardware

A single Proxmox node runs all VMs, the NAS holds the data, the backups and the services that must keep running without the node.

| Device | Hardware | Role |
|---|---|---|
| Proxmox node | Fujitsu Esprimo, i5-7500T (4 cores, HD 630 iGPU), 16 GB RAM | VMs `docker-ext`, `docker-int`, `k8s-int`, PBS |
| NAS | Synology DS218+ | Shares (NFS), PBS datastore, Dockhand, Infisical, monitoring, secondary DNS |
| Firewall | FortiGate | Routing and policies between the VLANs |
| WLAN | UniFi access points | Controller as a stack on the NAS |

### Network

Two VLANs on the Proxmox node separate public from internal services. The FortiGate routes between them and only forwards from the internet to `docker-ext`.

```mermaid
flowchart LR
    internet(("Internet"))
    clients["Clients<br/>LAN, WLAN"]
    remote["Remote<br/>Tailscale"]

    subgraph fw["FortiGate"]
        wan["WAN → docker-ext"]
        lan["LAN → all networks"]
    end

    subgraph pve["Proxmox VE"]
        subgraph vlan21["VLAN 21: internal"]
            int["docker-int<br/>traefik-int, AdGuard,<br/>Tailscale subnet router"]
            k8s["k8s-int<br/>k3s, ArgoCD"]
        end
        subgraph vlan20["VLAN 20: external"]
            ext["docker-ext<br/>traefik, CrowdSec, Authentik"]
        end
    end

    nas[("Synology NAS")]

    internet --> wan --> ext
    clients --> lan --> vlan21 & vlan20 & nas
    remote --> int
    int -- "NFS, separate NIC" --> nas

    style vlan20 stroke:#e8590c,stroke-width:2px
    style vlan21 stroke:#2f9e44,stroke-width:2px
    style wan stroke:#e8590c,stroke-width:2px
    style lan stroke:#2f9e44,stroke-width:2px
    linkStyle 0,1 stroke:#e8590c,stroke-width:2px
    linkStyle 2,3,4,5,6 stroke:#2f9e44,stroke-width:2px
    linkStyle 7 stroke-dasharray:5 5
```

- **Orange:** path from the internet, ends at `docker-ext`. Traefik there only lets through the routers from [`scripts/public-routers.txt`](scripts/public-routers.txt).
- **Green:** path from the LAN and remote. Tailscale needs no open port, the subnet router on `docker-int` advertises the networks ([ADR 0008](docs/adr/0008-tailscale-instead-of-wg-easy.md)).
- **Dashed:** NFS from `docker-int` via a separate NIC directly into the NAS's network, not through the FortiGate ([ADR 0006](docs/adr/0006-nfs-via-separate-nic-in-lan.md)).

NAS and Proxmox itself are in the management network. Why two VMs: [ADR 0005](docs/adr/0005-two-docker-vms-by-vlan.md).

| VLAN | Name | Hosts |
|---|---|---|
| 20 | external | `docker-ext`, services exposed to the internet |
| 21 | internal | `docker-int`, `k8s-int` |

### From change to running service

Dockhand and ArgoCD pull changes from `main` by themselves (GitOps). OpenTofu and Ansible run by hand from the same repo. Every change passes CI first, Renovate's updates too.

```mermaid
flowchart LR
    main["main<br/>commits and Renovate,<br/>only after green CI"]
    main -- "Git sync" --> dockhand["Dockhand on the NAS<br/>Hawser to the VMs"] --> stacks["Stacks on<br/>docker-ext, docker-int, NAS"]
    main -. "by hand" .-> iac["OpenTofu, Ansible"] --> pve["VMs on Proxmox"]
    main -- "Git sync" --> argocd["ArgoCD"] --> k8s["k8s/ on k8s-int"]
```

### Operations

Running services rely on a few shared building blocks:

| What | With | Where |
|---|---|---|
| Reverse proxy | Traefik, one instance per VM | [Reverse proxy](docs/updates-and-deploy.md#reverse-proxy-with-traefik) |
| Secrets | Infisical | [Secrets](docs/updates-and-deploy.md#secrets-with-infisical) |
| Updates | Renovate, automerge with exceptions | [Rules](docs/updates-and-deploy.md#what-gets-automerged) |
| Monitoring | Prometheus, Loki, Grafana; Beszel, Uptime Kuma, Dozzle on the NAS | [stacks/prometheus/](stacks/prometheus/README.md) |
| Backups | PBS, datastore on the NAS | [docs/proxmox-backup.md](docs/proxmox-backup.md) |
| Transcoding | iGPU with QuickSync for Jellyfin and Immich | [docs/igpu-transcoding.md](docs/igpu-transcoding.md) |

### Public and private

Values that would reveal the network or help an attacker live in a private repo next to this one ([ADR 0002](docs/adr/0002-public-repo.md)). `link.sh` there links them in as symlinks, this repo has a template for each.

| Private | Public counterpart |
|---|---|
| `ansible/inventory.ini` | [`inventory.example.ini`](ansible/inventory.example.ini) |
| `tofu/terraform.tfvars`, encrypted state | [`terraform.tfvars.example`](tofu/terraform.tfvars.example) |
| `.forbidden-patterns` (domain, addresses) | CI secret `FORBIDDEN_PATTERNS` ([`check-forbidden.sh`](scripts/check-forbidden.sh)) |
| Firewall details, open items (`TODO.md`) | ADRs state only the general point ([ADR 0001](docs/adr/0001-decisions-as-adrs.md)) |

Secrets are in neither repo: Infisical for the stacks, Bitwarden for the bootstrap secrets.

## Checks

The same hooks locally and in [CI](.github/workflows/ci.yaml). Hook versions in [`.pre-commit-config.yaml`](.pre-commit-config.yaml), those of pre-commit, tofu and Ansible in [`mise.toml`](mise.toml) ([ADR 0017](docs/adr/0017-mise-for-tool-versions.md)).

Once: install [mise](https://mise.jdx.dev/getting-started.html) and activate it in the shell, then `mise trust && mise install && pre-commit install`.

| What | Tool |
|---|---|
| Compose stacks | [`validate-compose.sh`](scripts/validate-compose.sh): `docker compose config`, fixed tags, healthchecks, network `proxy`, public routers only per allowlist |
| Kubernetes | [`validate-k8s.sh`](scripts/validate-k8s.sh): renders every Application in [`k8s/apps`](k8s/apps) (Helm, Kustomize, manifests) and validates it with kubeconform, CRDs via the [CRDs catalog](https://github.com/datreeio/CRDs-catalog) |
| Stack overview | [`check-stacks-readme.sh`](scripts/check-stacks-readme.sh): table in [stacks/README.md](stacks/README.md) complete, host and "public" as in the stacks |
| Generated tables | [`gen-docs.sh`](scripts/gen-docs.sh): databases and NAS ports in the docs, from the compose files |
| Links in the docs | lychee, only files and anchors in the repo |
| Ansible | ansible-lint (with `--syntax-check`) |
| OpenTofu | `tofu fmt`, `tofu validate` |
| Shell, YAML, workflows | shellcheck, yamllint, actionlint |
| Secrets, domain | gitleaks, [`check-forbidden.sh`](scripts/check-forbidden.sh) |
| Commit messages | Conventional Commits, locally as commit-msg hook, in CI with [`check-commits.sh`](scripts/check-commits.sh) |
| Database end of support | [`check-eol.sh`](scripts/check-eol.sh), not a hook: monthly [workflow](.github/workflows/eol.yaml), keeps an issue up to date |
