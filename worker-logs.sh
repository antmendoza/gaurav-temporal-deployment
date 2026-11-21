#!/usr/bin/env bash
# Follows the failover-worker logs in the clusters (global-namespace/demo/k8s).
#   ./worker-logs.sh          the cloud of the current kubectl context
#   ./worker-logs.sh aws|gcp  that cloud
#   ./worker-logs.sh all      both clouds, lines prefixed [aws] / [gcp]
set -euo pipefail

export AWS_PROFILE="${AWS_PROFILE:-temporal-euw3}"
AWS_CONTEXT="${AWS_CONTEXT:-arn:aws:eks:eu-west-3:238858505976:cluster/temporal-dev-antonio}"
GCP_CONTEXT="${GCP_CONTEXT:-gke_dse-demos_europe-west1_temporal-dev-antonio}"

case "${1:-}" in
  aws|gcp) clouds=("$1") ;;
  all) clouds=(aws gcp) ;;
  "")
    case "$(kubectl config current-context)" in
      arn:aws:eks:*) clouds=(aws) ;;
      gke_*) clouds=(gcp) ;;
      *) echo "current context is neither EKS nor GKE; pass aws, gcp or all" >&2; exit 1 ;;
    esac
    ;;
  *) echo "usage: $0 [aws|gcp|all]" >&2; exit 2 ;;
esac

trap 'kill $(jobs -p) 2>/dev/null' EXIT
for cloud in "${clouds[@]}"; do
  if [ "$cloud" = aws ]; then context="$AWS_CONTEXT"; else context="$GCP_CONTEXT"; fi
  kubectl --context "$context" -n temporal logs -f --tail 50 deploy/failover-worker 2>&1 \
    | awk -v prefix="[$cloud] " '{ print prefix $0; fflush() }' &
done
wait
