# Architecture Decision Records (ADR)

Important decisions in the homelab, one file per decision. Why ADRs and how they are written here: [ADR 0001](0001-decisions-as-adrs.md).

## Creating a new ADR

1. Copy the [template](0000-template.md) as `NNNN-short-title.md`, next free number, four digits.
2. Fill it in, status `accepted` with date.
3. Add it to the list below.

An accepted ADR is no longer changed in content:

- New decision: new ADR, the old one only gets the status `superseded by [NNNN](…)`.
- Addition without a new decision (residual risk, new insight): section with `(addendum YYYY-MM-DD)` at the end.
- Dead links and typos may be fixed.

## List

All ADRs by number. Superseded ones stay in the list with a link to their successor.

| No. | Decision | Status |
|---|---|---|
| [0001](0001-decisions-as-adrs.md) | Record decisions as ADRs | accepted (2026-11-08) |
| [0002](0002-public-repo.md) | Public repo, private parts in homelab-private | accepted (2026-11-08) |
| [0003](0003-infisical-for-secrets.md) | Infisical for secrets | accepted (2026-11-08) |
| [0004](0004-traefik-instead-of-npm.md) | Traefik instead of Nginx Proxy Manager | accepted (2026-11-08) |
| [0005](0005-two-docker-vms-by-vlan.md) | Two Docker VMs separated by VLAN | accepted (2026-11-20) |
| [0006](0006-nfs-via-separate-nic-in-lan.md) | NFS via a separate NIC in the LAN | accepted (2026-11-21) |
| [0007](0007-pbs-for-vm-backups.md) | PBS for VM backups, consistency via fs-freeze | accepted (2026-11-22) |
| [0008](0008-tailscale-instead-of-wg-easy.md) | Tailscale instead of wg-easy for remote access | accepted (2026-12-03) |
| [0009](0009-dockhand-for-deploys.md) | Dockhand for deploys | accepted (2026-12-04) |
| [0010](0010-renovate-with-automerge.md) | Renovate with automerge for minor, patch and digests | accepted (2026-12-04), for Ansible and OpenTofu superseded by [0016](0016-automerge-for-ansible-and-opentofu.md) |
| [0011](0011-application-dictates-database-version.md) | The application dictates the database version | accepted (2026-12-04), MongoDB part superseded by [0021](0021-unifi-on-docker-int.md) |
| [0012](0012-igpu-on-docker-ext.md) | iGPU on docker-ext for Jellyfin and Immich, ML on the CPU | accepted (2026-12-08) |
| [0013](0013-jellyfin-on-the-google-tv-stick.md) | Jellyfin on the Google TV stick: downmix audio in the app, prefer 1080p SDR | accepted (2026-12-08) |
| [0014](0014-compose-stays-k3s-as-lab.md) | Compose stays, k3s only as a lab | accepted (2026-12-08), superseded by [0015](0015-hybrid-k3s-for-internal-services.md) |
| [0015](0015-hybrid-k3s-for-internal-services.md) | Hybrid operation: k3s takes over simple internal services, Compose stays | accepted (2026-12-11), ingress superseded by [0019](0019-traefik-int-in-front-of-the-cluster.md) |
| [0016](0016-automerge-for-ansible-and-opentofu.md) | Automerge for Ansible collections and OpenTofu providers too, majors by hand | accepted (2026-12-11) |
| [0017](0017-mise-for-tool-versions.md) | mise for the versions of tofu, Ansible and pre-commit, no Dev Container | accepted (2026-12-17) |
| [0018](0018-argocd-app-of-apps.md) | ArgoCD with an app of apps in k8s/, bootstrapped by Ansible | accepted (2026-12-17) |
| [0019](0019-traefik-int-in-front-of-the-cluster.md) | traefik-int in front of the cluster, Traefik in k8s only for HTTP routing | accepted (2026-12-17) |
| [0021](0021-unifi-on-docker-int.md) | UniFi controller on docker-int with a current MongoDB | accepted (2026-12-19) |
