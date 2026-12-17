# Kubernetes

ArgoCD on `k8s-int` pulls everything in this folder from `main` (GitOps). `root.yaml` is the app of apps: each file in `apps/` is one Application, its Helm values or manifests live in a folder of the same name. Why: [ADR 0018](../docs/adr/0018-argocd-app-of-apps.md), which services: [ADR 0015](../docs/adr/0015-hybrid-k3s-for-internal-services.md).

```mermaid
flowchart LR
    root["root.yaml"] --> apps["apps/&lt;name&gt;.yaml<br/>Helm chart or path"] --> dir["&lt;name&gt;/<br/>values.yaml or manifests"]
```

| Path | Content |
|---|---|
| `root.yaml` | App of apps, applied once by the bootstrap |
| `apps/` | One Application per component, chart versions for Renovate |
| `<name>/` | Helm values or plain manifests of the component |

## Bootstrap

The role `argocd` in [`k8s.yml`](../ansible/README.md#k3s-node) installs the chart from [`apps/argocd.yaml`](apps/argocd.yaml) once with Helm, then applies `root.yaml`. From then on ArgoCD manages itself, the role does nothing on later runs.

## Access

`traefik-int` passes every host without its own router to Traefik in the cluster ([ADR 0019](../docs/adr/0019-traefik-int-in-front-of-the-cluster.md)). An IngressRoute matches the first label only, e.g. ``HostRegexp(`^argocd\.`)``, so ArgoCD is at `argocd.<domain>`.
