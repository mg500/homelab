# 0015. Hybrid operation: k3s takes over simple internal services, Compose stays

Status: accepted (2026-12-11), ingress and DNS rewrite superseded by [0019](0019-traefik-int-in-front-of-the-cluster.md)

## Context

According to [0014](0014-compose-stays-k3s-as-lab.md) the production services run on Compose (two Docker VMs by VLAN, [0005](0005-two-docker-vms-by-vlan.md)), deployed with Dockhand ([0009](0009-dockhand-for-deploys.md)). Next to it, a k3s VM `k8s-lab` is planned for learning only.

For the learning effect, Kubernetes should become more than a lab. A complete migration was played through on 2026-12-11 and rejected:

- There is only one Proxmox node with 16 GB RAM and 4 cores. Kubernetes brings no availability there, but costs roughly 2–3 GB more RAM than Compose for the same services (control plane, ArgoCD, operators).
- The separation by VLAN ([0005](0005-two-docker-vms-by-vlan.md)) would need either two clusters or one cluster spanning both VLANs. In the second case, traffic between pods would bypass the firewall in the overlay, and the separation would depend on NetworkPolicies.
- Services with hardware or host networking (Jellyfin with iGPU, Home Assistant, AdGuard) fit Kubernetes worst and gain nothing there.
- `docker-int` carries the services needed to repair a broken cluster: DNS (AdGuard), remote access (Tailscale), the internal Traefik. They must not depend on the cluster.

## Decision

We run Compose and Kubernetes side by side. A k3s VM (single node, VLAN 21, later named `k8s-int`) runs next to `docker-int` and takes over internal services step by step that meet these criteria:

- reachable internally only, no public service
- no special hardware, no host networking
- may be down for a day

Stateless services move first, services with data later. Staying on Compose: everything on `docker-ext` and on the NAS, and on `docker-int` everything the cluster depends on or that needs hardware or host networking (e.g. AdGuard, Tailscale, Home Assistant, traefik-int). ArgoCD deploys the k8s part, Dockhand keeps deploying the rest.

## Alternatives

- **Everything on Kubernetes (two clusters by VLAN, ArgoCD in the internal one):** the most GitOps, but too much RAM on one node, and DNS, VPN and home automation would depend on the cluster. The first attempt already failed because of the scope ([0014](0014-compose-stays-k3s-as-lab.md)).
- **Move docker-int entirely to Kubernetes:** DNS, Tailscale and Home Assistant would then be in the cluster, see context.
- **One cluster with one node per VLAN:** instructive (scheduling, taints, NetworkPolicies), but the firewall is no longer the boundary between the nodes, and traffic between the VLANs is slow ([0006](0006-nfs-via-separate-nic-in-lan.md)).
- **Another node just for operation:** brings nothing on the same hardware. For multi-node, k3d or kind locally are enough, or a second machine as an agent in the lab only.
- **Stay with 0014 (lab only):** little risk, but little learning, because nothing runs day to day.

## Consequences

- Two platforms and two deploy paths (Dockhand and ArgoCD). Renovate serves both.
- Migration per service as in the move to `docker-int`: deploy in the cluster, test with `curl --resolve`, point the DNS rewrite in AdGuard to the k8s VM, then remove it from `docker-int`. Going back is possible at any time via the old rewrite.
- The cluster has its own Traefik as ingress. Forward auth goes to Authentik on `docker-ext`, as with traefik-int.
- Secrets come from Infisical via the External Secrets Operator. Infisical stays outside the cluster.
- Storage: `local-path` on the VM's data disk, backup via PBS like the Docker VMs ([0007](0007-pbs-for-vm-backups.md)). No Longhorn, no databases on NFS. If a service needs NFS, the VM gets its own NIC in the NAS's network like `docker-int` ([0006](0006-nfs-via-separate-nic-in-lan.md)).
- RAM shifts from `docker-int` to the k8s VM, plus about 1.5 GB for k3s and ArgoCD.
- Only migrate a service with data after a restore from PBS has been tested in the cluster.
- Revisit when more hardware arrives (second node, more RAM) or when the cluster causes more work day to day than the Docker VMs.

## References

- Supersedes [0014](0014-compose-stays-k3s-as-lab.md)
- [ansible/README.md](../../ansible/README.md#k3s-node), [tofu/README.md](../../tofu/README.md)
- Open items in the private repo (`TODO.md`, section Kubernetes)
