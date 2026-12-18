#!/usr/bin/env bash
# Renders every Helm chart in k8s/apps with its values and validates the result, like ArgoCD would
# see it. CRDs (Application, IngressRoute) via the CRDs catalog. Tools from mise.toml.
set -euo pipefail
cd "$(dirname "$0")/.."

kubeconform() {
  # The schema catalog has no CustomResourceDefinition, the CRDs come unchanged from the charts
  command kubeconform -strict -summary -skip CustomResourceDefinition -schema-location default \
    -schema-location 'https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json' "$@"
}

kubeconform k8s/root.yaml k8s/apps/*.yaml

for app in k8s/apps/*.yaml; do
  chart=$(yq '.spec.sources[0].chart // ""' "$app")
  [[ -n $chart ]] || continue
  args=()
  while read -r file; do
    args+=(-f "${file#\$values/}")
  done < <(yq '.spec.sources[0].helm.valueFiles[]' "$app")
  echo "$app"
  helm template "$(yq '.spec.sources[0].helm.releaseName // .metadata.name' "$app")" "$chart" \
    --repo "$(yq '.spec.sources[0].repoURL' "$app")" \
    --version "$(yq '.spec.sources[0].targetRevision' "$app")" \
    --namespace "$(yq '.spec.destination.namespace' "$app")" \
    "${args[@]}" | kubeconform
done
