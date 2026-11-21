#!/usr/bin/env bash
# AWS side of the global-namespace setup. Run from anywhere:
#   global-namespace/aws.sh deploy    infra (Terraform) + Temporal with the aws overlay
#   global-namespace/aws.sh destroy   uninstall Temporal, then destroy the infra
set -euo pipefail

rm -rf ~/.aws/sso/cache ~/.aws/cli/cache
export AWS_PROFILE="${AWS_PROFILE:-temporal-euw3}"
export AWS_REGION="${AWS_REGION:-eu-west-3}"
export TF_VAR_region="$AWS_REGION"
export REGION="$AWS_REGION"
export TF_VAR_name_suffix="${TF_VAR_name_suffix:-antonio}"
export KUBECONFIG="${KUBECONFIG_AWS:-$HOME/.kube/config-aws}"

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$REPO_ROOT"

login() {
  aws sts get-caller-identity >/dev/null 2>&1 || aws sso login
  aws sts get-caller-identity
}

# The cluster state lives in the bucket the bootstrap stack creates, one workspace per region. "apply" creates the bucket first.
init_cluster_backend() {
  terraform -chdir=terraform/bootstrap init -input=false >/dev/null
  terraform -chdir=terraform/bootstrap workspace select -or-create "$AWS_REGION"
  if [ "${1:-}" = apply ]; then terraform -chdir=terraform/bootstrap apply; fi
  local bucket
  bucket="$(terraform -chdir=terraform/bootstrap output -raw bucket_name)"
  terraform -chdir=terraform/cluster init -input=false -reconfigure \
    -backend-config="bucket=$bucket" \
    -backend-config="region=$AWS_REGION"
}

deploy() {
  init_cluster_backend apply
  terraform -chdir=terraform/cluster apply

  echo
  echo "AWS NAT EIP (goes in gcp-values.yaml):"
  terraform -chdir=terraform/cluster state show 'module.vpc.aws_eip.nat[0]' | grep public_ip

  if grep -q '<GCP_NAT_IP>' global-namespace/aws-values.yaml; then
    echo "global-namespace/aws-values.yaml still has <GCP_NAT_IP>; fill it in (README step 4) and rerun." >&2
    exit 1
  fi

  EXTRA_VALUES=global-namespace/aws-values.yaml,global-namespace/monitoring-values.yaml ./helm/deploy.sh

  # Without the overlay the cluster comes up as "active" and writes that into the database.
  helm -n temporal get values temporal | grep -q 'currentClusterName: aws' \
    || { echo "overlay not applied: currentClusterName is not aws" >&2; exit 1; }

  echo
  echo "Next: connect the clusters and create the namespace (README steps 6-7)."
}

destroy() {
  init_cluster_backend
  aws eks update-kubeconfig \
    --name "$(terraform -chdir=terraform/cluster output -raw cluster_name)" \
    --region "$AWS_REGION" \
    --role-arn "$(terraform -chdir=terraform/cluster output -raw eks_admin_role_arn)" || true

  # The LoadBalancer services own NLBs Terraform doesn't know about; they block deleting the VPC.
  if kubectl get namespace temporal >/dev/null 2>&1; then
    kubectl -n temporal delete deployment failover-worker --ignore-not-found
    helm -n temporal uninstall temporal --wait || true
    echo "waiting for the LoadBalancer services to go..."
    while kubectl -n temporal get svc -o jsonpath='{.items[*].spec.type}' | grep -q LoadBalancer; do
      sleep 5
    done
  fi

  terraform -chdir=terraform/cluster destroy
}

case "${1:-}" in
  login)  login;;
  deploy)  login; deploy ;;
  destroy) login; destroy ;;
  *) echo "usage: $0 deploy|destroy" >&2; exit 2 ;;
esac
