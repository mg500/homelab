# 0020. Where the Kubernetes objects of a service come from

Status: proposed (2026-12-18)

## Context

With stage 1 of [0015](0015-hybrid-k3s-for-internal-services.md) (cyberchef, bentopdf) the first services move to `k8s-int`. Many self-hosted services have no official Helm chart. Open is where the Kubernetes objects of such a service come from and how they are maintained.

- ArgoCD syncs one Application per file in `k8s/apps/`, values come from Git via `$values`, no wrapper chart ([0018](0018-argocd-app-of-apps.md)).
- Renovate should raise chart versions and images, as for Compose ([0010](0010-renovate-with-automerge.md)).
- Little maintenance pays off in the long run, but the cluster is also for learning ([0015](0015-hybrid-k3s-for-internal-services.md)). Each way should have been tried before one becomes the default.

## Options

| Option | Maintenance | Learning | Notes |
|---|---|---|---|
| Official chart of the project | low | little | first choice where it exists and is maintained (ArgoCD, Traefik) |
| Community chart | low, if maintained | little | check releases and image policy. Bitnami moved its free images to a legacy repo in 2025 |
| [bjw-s app-template](https://bjw-s-labs.github.io/helm-charts/docs/app-template/) | low, one values file per service | values format, not templating | generic chart, successor of the k8s-at-home charts |
| Own chart per service | high, templates per service | Helm templating | full control |
| Own generic chart in the repo | high once, then low | Helm templating, library charts | like app-template, maintained alone |
| Plain manifests or Kustomize | medium, about 60 lines per service | Kubernetes objects directly | no Helm, Renovate reads images directly |

## Decision

Not decided yet. The services of [0015](0015-hybrid-k3s-for-internal-services.md) try the options one after another, starting with app-template for cyberchef and bentopdf. The ADR is accepted or replaced once there is experience with several options.

Questions for the comparison:

- How much changes on a version update, how often is manual work needed?
- How readable is a diff in a PR?
- How quickly is a new service added?
- How well does Renovate find chart and image?

## Consequences

- Until then the options exist side by side in `k8s/`. The conventions every app follows regardless of the option are in [k8s/README.md](../../k8s/README.md#conventions).
- The CI renders every chart with its values and validates it ([`scripts/validate-k8s.sh`](../../scripts/validate-k8s.sh)), so every option is checked the same way.

## References

- [k8s/apps/cyberchef.yaml](../../k8s/apps/cyberchef.yaml) (app-template)
- Open items in the private repo (`TODO.md`, section Kubernetes)
