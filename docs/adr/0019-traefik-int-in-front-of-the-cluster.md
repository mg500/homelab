# 0019. traefik-int in front of the cluster, Traefik in k8s only for HTTP routing

Status: accepted (2026-12-17)

## Context

[0015](0015-hybrid-k3s-for-internal-services.md) planned a Traefik of its own in the cluster with TLS, forward auth to Authentik and a DNS rewrite per service to `k8s-int`. When ArgoCD got its first UI ([0018](0018-argocd-app-of-apps.md)) the question was how to reach services in the cluster without `kubectl port-forward`.

- `traefik-int` on `docker-int` already has the wildcard certificate, `lan-only`, the Authentik middleware and a file provider for routes outside Docker. AdGuard points all internal names to it (wildcard).
- TLS in the cluster would need cert-manager and the DNS provider's API key in the cluster (External Secrets, not set up yet), more RAM on a small node, and Authentik a second time.
- The domain must not appear in the public repo ([0002](0002-public-repo.md)), k8s manifests have no variables like Compose.

## Decision

`traefik-int` stays the only entry point for internal names. A catch-all router with the lowest priority sends every host without its own router over HTTP to a Traefik in the cluster, which only routes by host (entrypoint `web`, no TLS). Routes in the cluster match the first label only (``HostRegexp(`^argocd\.`)``), so the domain stays out of `k8s/`. Services that need Authentik get their own router in `traefik-int` with the middleware, pointing to the cluster as well.

## Alternatives

- **Traefik in the cluster with its own TLS (plan in 0015):** the most Kubernetes, but cert-manager, a secret for the DNS challenge, more RAM, Authentik twice and another firewall rule. Becomes the way if `docker-int` is ever replaced entirely by the cluster.
- **traefik-int directly to NodePorts:** no ingress in the cluster, a route and a port per service by hand. Rejected.

## Consequences

- Moving a service from Compose to k8s needs no DNS change and no route in `traefik-int`: stop the container, add the IngressRoute in `k8s/`. Going back works the same way.
- The cluster is reachable only through `docker-int`. That fits 0015 (`docker-int` must not depend on the cluster, the other way round is fine). Clients need no access to `k8s-int`, the firewall rules stay as they are.
- Between the VMs the traffic is plain HTTP, inside VLAN 21 only. Traefik in the cluster trusts `X-Forwarded-*` from anywhere, because only VLAN 21 reaches its port.
- Unknown hosts end up at the cluster's Traefik and get a 404 there instead of from `traefik-int`.
- ArgoCD needs the real domain later for OIDC, it comes as a secret, not from the repo.
- Revisit when `docker-int` is to be replaced by the cluster (then TLS in the cluster, see alternatives).

## References

- Partly supersedes [0015](0015-hybrid-k3s-for-internal-services.md) (ingress, DNS rewrite per service)
- [stacks/traefik-int/compose.yaml](../../stacks/traefik-int/compose.yaml) (router `k8s`), [k8s/traefik/values.yaml](../../k8s/traefik/values.yaml)
