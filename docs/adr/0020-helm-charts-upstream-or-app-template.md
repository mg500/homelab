# 0020. Helm charts: upstream chart or app-template, no own charts

Status: accepted (2026-12-18)

## Context

With stage 1 of [0015](0015-hybrid-k3s-for-internal-services.md) (cyberchef, bentopdf) the first services move to `k8s-int`. Most self-hosted services have no official Helm chart. Open was where the Kubernetes objects of such a service come from and how they are maintained.

- ArgoCD syncs one Application per file in `k8s/apps/`, values come from Git via `$values`, no wrapper chart ([0018](0018-argocd-app-of-apps.md)).
- The first attempt ([0014](0014-compose-stays-k3s-as-lab.md)) had one own chart per service, each with its own templates, versions and `Chart.lock`. Too much to maintain.
- Renovate should raise chart versions and images, as for Compose ([0010](0010-renovate-with-automerge.md)).
- Many community charts are unmaintained. Bitnami moved its free images to a legacy repo in 2025.

## Decision

Each service gets exactly one of these, in this order:

1. **Official chart of the project**, if maintained (e.g. ArgoCD, Traefik).
2. **[bjw-s app-template](https://bjw-s-labs.github.io/helm-charts/docs/app-template/)**, a generic chart that builds Deployment, Service, PVC etc. from values. Only `k8s/<name>/values.yaml` is written per service.
3. **Plain manifests** in `k8s/<name>/` only if neither fits.

We write no own charts and use no Bitnami or other third-party charts for single apps.

Rules for every app:

| Rule | Why |
|---|---|
| Chart version and image tag pinned, never `latest` | Renovate raises them, Git shows what runs |
| Values only where they differ from the chart's defaults | upgrades stay readable |
| One namespace per app (`CreateNamespace=true`) | isolation, clean deletion |
| Resource requests and memory limit | small node, one app must not take the others down |
| Non-root, no privilege escalation, capabilities dropped, seccomp `RuntimeDefault` | defaults of the Kubernetes Pod Security Standard `restricted` |
| Liveness and readiness probes | app-template sets none by default |
| Routes as IngressRoute matching the first label | [0019](0019-traefik-int-in-front-of-the-cluster.md) |
| CI renders every chart with its values and validates it (`kubeconform`) | errors show up in the PR, not only in ArgoCD |

## Alternatives

- **Own chart per service:** full control, but templates, labels and helpers copied for every service. That was the burden of the first attempt.
- **Own generic library chart:** the same as app-template, only maintained alone.
- **Plain manifests or Kustomize for everything:** the most transparent and good for learning, but about 60 lines of boilerplate per service, and image updates and conventions repeated in every file.
- **Community charts (Bitnami, TrueCharts, k8s-at-home):** often unmaintained or with changed image policies. app-template is the successor of the k8s-at-home charts and widely used in homelabs.

## Consequences

- A new service is two files: `k8s/apps/<name>.yaml` and `k8s/<name>/values.yaml`. Renovate raises the chart version in the Application and the image tag in the values.
- app-template is a dependency for many apps. A major can change the values format, so majors stay manual ([0010](0010-renovate-with-automerge.md)).
- The Kubernetes objects are hidden behind values. `helm template` with the values shows what is applied, the CI does the same in [`scripts/validate-k8s.sh`](../../scripts/validate-k8s.sh).
- Revisit when app-template is no longer maintained or a service needs objects it cannot build.

## References

- [k8s/README.md](../../k8s/README.md), [k8s/apps/cyberchef.yaml](../../k8s/apps/cyberchef.yaml)
- [Pod Security Standards](https://kubernetes.io/docs/concepts/security/pod-security-standards/)
