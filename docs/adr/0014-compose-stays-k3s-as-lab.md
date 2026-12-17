# 0014. Compose stays, k3s only as a lab

Status: accepted (2026-12-08), superseded by [0015](0015-hybrid-k3s-for-internal-services.md)

## Context

The services run as compose stacks on two Docker VMs, deployed from the Git repo ([0009](0009-dockhand-for-deploys.md)). Kubernetes is interesting for learning and implements GitOps (ArgoCD, Flux) more consistently.

An earlier attempt with k3s, ArgoCD, Longhorn and Sealed Secrets was abandoned in favor of Compose because of its complexity. There is only one Proxmox node with 16 GB RAM, so high availability is not possible anyway.

## Decision

The production services stay on Compose. Kubernetes runs as a separate VM `k8s-lab` (k3s, single node) for learning, only with non-critical, preferably stateless services. ArgoCD comes there as the next step.

## Alternatives

- **Everything on k3s:** GitOps from a single mold, but storage, secrets and ingress bring a lot of complexity without any gain in availability on one node. The first attempt failed because of that.
- **No Kubernetes:** simplest, but nothing to learn.
- **Only locally with k3d or kind:** good for multi-node experiments, but does not run permanently. Remains as a complement.

## Consequences

- Two platforms to maintain: Ansible role `k3s`, k3s updates via Renovate without automerge.
- No production stacks with data on k3s. Keep the lab simple: `local-path` and NFS, no Longhorn.
- The VM shares the node's CPU and RAM with the Docker VMs.
- Revisit when the lab runs stably with ArgoCD or more nodes are added. Then deploys ([0009](0009-dockhand-for-deploys.md)) can move to Kubernetes too.

## References

- [ansible/README.md](../../ansible/README.md#k3s-node), [tofu/README.md](../../tofu/README.md)
- Old state of the k3s lab as a template in the private repo (`k8s/`)
