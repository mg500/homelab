# Kubernetes

ArgoCD on `k8s-int` pulls everything in this folder from `main` (GitOps). `root.yaml` is the app of apps: each file in `apps/` is one Application, its Helm values or manifests live in a folder of the same name. Why: [ADR 0018](../docs/adr/0018-argocd-app-of-apps.md), which services: [ADR 0015](../docs/adr/0015-hybrid-k3s-for-internal-services.md), which charts: [ADR 0020](../docs/adr/0020-helm-charts-upstream-or-app-template.md).

```mermaid
flowchart LR
    root["root.yaml"] --> apps["apps/&lt;name&gt;.yaml<br/>Helm chart or path"] --> dir["&lt;name&gt;/<br/>values.yaml or manifests"]
```

| Path | Content |
|---|---|
| `root.yaml` | App of apps, applied once by the bootstrap |
| `apps/` | One Application per component, chart versions for Renovate |
| `<name>/` | Helm values or plain manifests of the component |

## Adding a service

Services without an official chart use the generic [app-template](https://bjw-s-labs.github.io/helm-charts/docs/app-template/), so a service is two files. [`cyberchef`](cyberchef/values.yaml) is the template for a service without state, the rules are in [ADR 0020](../docs/adr/0020-helm-charts-upstream-or-app-template.md).

| Step | What | Where |
|---|---|---|
| 1 | Copy the Application, adjust name and namespace | [`apps/cyberchef.yaml`](apps/cyberchef.yaml) |
| 2 | Values: image, port, resources, probes, IngressRoute | [`cyberchef/values.yaml`](cyberchef/values.yaml) |
| 3 | Check locally, CI does the same | `mise exec -- scripts/validate-k8s.sh` ([script](../scripts/validate-k8s.sh)) |
| 4 | Merge, ArgoCD syncs. Stop the Compose stack in Dockhand, then the catch-all of `traefik-int` routes to the cluster | [Access](#access) |

## Bootstrap

The role `argocd` in [`k8s.yml`](../ansible/README.md#k3s-node) installs the chart from [`apps/argocd.yaml`](apps/argocd.yaml) once with Helm, then applies `root.yaml`. From then on ArgoCD manages itself, the role does nothing on later runs.

## Access

`traefik-int` passes every host without its own router to Traefik in the cluster ([ADR 0019](../docs/adr/0019-traefik-int-in-front-of-the-cluster.md)). An IngressRoute matches the first label only, e.g. ``HostRegexp(`^argocd\.`)``, so ArgoCD is at `argocd.<domain>`.
