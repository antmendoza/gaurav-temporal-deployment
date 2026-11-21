#!/usr/bin/env bash
# Deletes workflows in a namespace through the admintools pod of the namespace's active cluster,
# then waits until visibility shows none left. Running ones are terminated first.
#
#   ./delete-workflows.sh          find the active cluster through the current kubectl context
#   ./delete-workflows.sh aws|gcp  find it through that cluster
#
# NAMESPACE (default replicated) and QUERY (default: every workflow) are read from the env.
#
# A query delete runs as a batch job, and StartBatchOperation isn't forwarded from the passive
# cluster (selected-apis-forwarding), so it has to go to the active one. The deletes replicate, so
# one run clears both clusters.
set -euo pipefail

NAMESPACE="${NAMESPACE:-replicated}"
QUERY="${QUERY:-StartTime > '1970-01-01T00:00:00Z'}"
AWS_CONTEXT="arn:aws:eks:eu-west-3:238858505976:cluster/temporal-dev-antonio"
GCP_CONTEXT="gke_dse-demos_europe-west1_temporal-dev-antonio"
# The EKS token comes from the aws CLI, which needs the SSO profile.
export AWS_PROFILE="${AWS_PROFILE:-temporal-euw3}"

case "${1:-}" in
  aws) context="$AWS_CONTEXT" ;;
  gcp) context="$GCP_CONTEXT" ;;
  "") context="$(kubectl config current-context)" ;;
  *) echo "usage: $0 [aws|gcp]" >&2; exit 2 ;;
esac

temporal() {
  kubectl --context "$context" -n temporal exec deploy/temporal-admintools -- \
    temporal --namespace "$NAMESPACE" "$@"
}

active="$(temporal operator namespace describe --namespace "$NAMESPACE" \
  | awk '/ReplicationConfig.ActiveClusterName/ {print $2}')"
case "$active" in
  aws) context="$AWS_CONTEXT" ;;
  gcp) context="$GCP_CONTEXT" ;;
  *) echo "unexpected active cluster '$active'" >&2; exit 1 ;;
esac

echo "active cluster: $active ($context)"
echo "namespace: $NAMESPACE  query: $QUERY"
before="$(temporal workflow count --query "$QUERY" | awk '/Total/ {print $2}')"
echo "workflows matching: $before"
if [ "$before" = 0 ]; then
  exit 0
fi

read -r -p "Delete them? [y/N] " answer
[ "$answer" = y ] || [ "$answer" = Y ] || exit 1

temporal workflow delete --query "$QUERY" --reason "delete-workflows.sh" --yes

# The delete runs as a batch job; visibility catches up a few seconds behind it.
for _ in $(seq 1 60); do
  left="$(temporal workflow count --query "$QUERY" | awk '/Total/ {print $2}')"
  echo "left: $left"
  [ "$left" = 0 ] && exit 0
  sleep 5
done
echo "still $left left after 5 minutes; check the batch job with: temporal batch list --namespace $NAMESPACE" >&2
exit 1
