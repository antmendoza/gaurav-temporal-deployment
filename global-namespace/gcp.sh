#!/usr/bin/env bash
# GCP side of the global-namespace setup. Run from anywhere:
#   global-namespace/gcp.sh deploy    infra (Terraform) + Temporal with the gcp overlay
#   global-namespace/gcp.sh destroy   uninstall Temporal, then destroy the infra
set -euo pipefail

export TF_VAR_project_id="${TF_VAR_project_id:-dse-demos}"
export TF_VAR_region="${TF_VAR_region_gcp:-europe-west1}"
export TF_VAR_name_suffix="${TF_VAR_name_suffix:-antonio}"
export KUBECONFIG="${KUBECONFIG_GCP:-$HOME/.kube/config-gcp}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

login() {
  gcloud auth print-access-token >/dev/null 2>&1 || gcloud auth login
  gcloud auth application-default print-access-token >/dev/null 2>&1 || gcloud auth application-default login
  gcloud config set project "$TF_VAR_project_id"
}

# The cluster state lives in the bucket the bootstrap stack creates, one workspace per region. "apply" creates the bucket first.
init_cluster_backend() {
  terraform -chdir=gcp/terraform/bootstrap init -input=false >/dev/null
  terraform -chdir=gcp/terraform/bootstrap workspace select -or-create "$TF_VAR_region"
  if [ "${1:-}" = apply ]; then terraform -chdir=gcp/terraform/bootstrap apply; fi
  local bucket
  bucket="$(terraform -chdir=gcp/terraform/bootstrap output -raw bucket_name)"
  terraform -chdir=gcp/terraform/cluster init -input=false -reconfigure -backend-config="bucket=$bucket"
}

deploy() {
  init_cluster_backend apply
  terraform -chdir=gcp/terraform/cluster apply

  echo
  echo "GCP Cloud NAT IP (goes in aws-values.yaml):"
  terraform -chdir=gcp/terraform/cluster output -raw nat_ip
  echo

  if grep -q '<AWS_NAT_EIP>' global-namespace/gcp-values.yaml; then
    echo "global-namespace/gcp-values.yaml still has <AWS_NAT_EIP>; fill it in (README step 4) and rerun." >&2
    exit 1
  fi

  EXTRA_VALUES=global-namespace/gcp-values.yaml,global-namespace/monitoring-values.yaml ./gcp/helm/deploy.sh

  # Without the overlay the cluster comes up as "active" and writes that into the database.
  helm -n temporal get values temporal | grep -q 'currentClusterName: gcp' \
    || { echo "overlay not applied: currentClusterName is not gcp" >&2; exit 1; }

  echo
  echo "Next: connect the clusters and create the namespace (README steps 6-7)."
}

destroy() {
  init_cluster_backend
  gcloud container clusters get-credentials \
    "$(terraform -chdir=gcp/terraform/cluster output -raw cluster_name)" \
    --region "$TF_VAR_region" --project "$TF_VAR_project_id" || true

  # The LoadBalancer services own load balancers Terraform doesn't know about; they block deleting the VPC.
  if kubectl get namespace temporal >/dev/null 2>&1; then
    kubectl -n temporal delete deployment failover-worker --ignore-not-found
    helm -n temporal uninstall temporal --wait || true
    echo "waiting for the LoadBalancer services to go..."
    while kubectl -n temporal get svc -o jsonpath='{.items[*].spec.type}' | grep -q LoadBalancer; do
      sleep 5
    done
  fi

  terraform -chdir=gcp/terraform/cluster destroy
}

case "${1:-}" in
  login)  login;;
  deploy)  login; deploy ;;
  destroy) login; destroy ;;
  *) echo "usage: $0 deploy|destroy" >&2; exit 2 ;;
esac
