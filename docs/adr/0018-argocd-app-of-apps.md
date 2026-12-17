# 0018. ArgoCD with an app of apps in k8s/, bootstrapped by Ansible

Status: accepted (2026-12-17)

## Context

According to [0015](0015-hybrid-k3s-for-internal-services.md) ArgoCD deploys the services on `k8s-int`. Open were where the manifests live, how ArgoCD itself gets into the cluster and how it stays up to date.

- `k8s-int` is a small VM, ArgoCD must stay small.
- The first attempt ([0014](0014-compose-stays-k3s-as-lab.md)) used a wrapper chart, a separate repo with a GitHub token and Helm on the node. Too many moving parts.
- Versions should be raised by Renovate like everywhere else ([0010](0010-renovate-with-automerge.md)).
- The node is already set up by Ansible (`k8s.yml`), a rebuild should stay one command.

## Decision

The manifests live in `k8s/` in this public repo. An app of apps (`k8s/root.yaml`) syncs one Application per file in `k8s/apps/`, ArgoCD included: it manages itself from the upstream Helm chart. The values come from Git as a second source of the same Application (`$values/k8s/argocd/values.yaml`), so no wrapper chart is needed.

The Ansible role `argocd` in `k8s.yml` installs the chart version from `k8s/apps/argocd.yaml` once with Helm from the Mac and applies the root app. On later runs it does nothing. ArgoCD runs without Dex, notifications and ApplicationSet controller.

## Alternatives

- **Flux:** lighter, but no UI, and ArgoCD is already set in [0015](0015-hybrid-k3s-for-internal-services.md).
- **Separate repo for the manifests:** needs a token or deploy key, splits changes that belong together (e.g. a service moving from Compose to k8s).
- **Wrapper chart (own `Chart.yaml` with the upstream chart as dependency plus `values.yaml`):** the way of the first attempt. Pins version and values in one chart, but needs `Chart.lock`, `helm dependency update` and a second Renovate path. An Application with two sources (chart and values from Git) does the same with one file.
- **ApplicationSet with a Git generator instead of one file per app:** saves a few lines, but costs another controller and RAM, and per-app settings get harder.
- **Bootstrap script:** simple, but a second step next to `k8s.yml` and an extra tool (`yq`) to read the chart version. Ansible reads YAML itself.
- **k3s Helm controller (`HelmChart` in the manifests folder):** would keep owning the release and fight with ArgoCD.
- **Helm on the node:** another binary and version to maintain on the host. Helm runs on the Mac (mise) instead, against the kubeconfig from the role `k3s`.

## Consequences

- A merge to `main` deploys to the cluster, like Dockhand for Compose. Renovate raises chart versions in `k8s/apps/`, the bootstrap reads the version from there, so there is one place for it.
- The public repo URL is in the manifests, no credentials needed. Secrets never go into `k8s/`, they come from Infisical via the External Secrets Operator (open).
- Without Dex there is only the local admin until OIDC via Authentik is set up.
- A rebuild is `tofu apply` and `ansible-playbook k8s.yml`, ArgoCD restores the rest from Git. Data in PersistentVolumes comes from PBS.
- The bootstrap needs Helm on the machine running Ansible, not only on the node.
- Revisit when the RAM of `k8s-int` no longer suffices for ArgoCD or when ApplicationSets would save real work.

## References

- [k8s/README.md](../../k8s/README.md), [role `argocd`](../../ansible/roles/argocd/tasks/main.yml)
- Open items in the private repo (`TODO.md`, section Kubernetes)
