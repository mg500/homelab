#!/usr/bin/env bash
# Renders every Application in k8s/apps like ArgoCD would (Helm chart with values, Kustomize or
# plain manifests from this repo) and validates the result. CRDs (Application, IngressRoute) via
# the CRDs catalog. Tools from mise.toml.
set -euo pipefail
cd "$(dirname "$0")/.."

# Schemas of the Kubernetes version that runs on the node, not of the latest one
k8s_version=$(sed -n 's/^k3s_version: v\([0-9.]*\)+.*/\1/p' ansible/group_vars/k8s/main.yml)

# Downloaded schemas are kept, CI restores the folder: fewer requests that GitHub can reject
cache=${XDG_CACHE_HOME:-$HOME/.cache}/kubeconform
mkdir -p "$cache"

catalog='https://raw.githubusercontent.com/datreeio/CRDs-catalog/main/{{.Group}}/{{.ResourceKind}}_{{.ResourceAPIVersion}}.json'

kubeconform() {
  # The schema catalog has no CustomResourceDefinition, the CRDs come unchanged from the charts
  command kubeconform -strict -summary -kubernetes-version "$k8s_version" -cache "$cache" \
    -skip CustomResourceDefinition -schema-location default -schema-location "$catalog" "$@"
}

# Only Applications, straight from the catalog: the default location answers 404, which is never cached
command kubeconform -strict -summary -cache "$cache" -schema-location "$catalog" k8s/root.yaml k8s/apps/*.yaml

for app in k8s/apps/*.yaml; do
  echo "$app"
  ns=$(yq '.spec.destination.namespace' "$app")
  # Single source or multiple sources, the ref-only source ($values) has neither chart nor path
  count=$(yq '(.spec.sources // [.spec.source]) | length' "$app")
  for ((i = 0; i < count; i++)); do
    src=$(yq "(.spec.sources // [.spec.source])[$i]" "$app")
    chart=$(yq '.chart // ""' <<<"$src")
    path=$(yq '.path // ""' <<<"$src")
    if [[ -n $chart ]]; then
      args=()
      while read -r file; do
        [[ -n $file ]] && args+=(-f "${file#\$values/}")
      done < <(yq '.helm.valueFiles[]' <<<"$src")
      helm template "$(yq ".helm.releaseName // \"$(yq '.metadata.name' "$app")\"" <<<"$src")" "$chart" \
        --repo "$(yq '.repoURL' <<<"$src")" --version "$(yq '.targetRevision' <<<"$src")" \
        --namespace "$ns" "${args[@]}" | kubeconform
    elif [[ -f $path/kustomization.yaml ]]; then
      kustomize build "$path" | kubeconform
    elif [[ -n $path ]]; then
      kubeconform "$path"
    fi
  done
done
