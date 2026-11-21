#!/usr/bin/env bash
# Deletes workflows in a namespace through the cluster's admintools pod, then waits until the
# namespace's visibility shows none left. Running ones are terminated first.
#
#   global-namespace/delete-workflows.sh [--local] [kube-context]
#
#   kube-context  cluster to send the delete to (default: current context)
#   --local       delete on this cluster only, without forwarding to the active one
#
# NAMESPACE (default replicated) and QUERY (default: every workflow) are read from the env.
#
# In a global namespace a delete removes the workflow from every replica, and a delete sent to the
# passive cluster is forwarded to the active one, so one run normally clears both clusters.
# --local is for leftovers on one cluster, e.g. after the clusters stopped replicating.
set -euo pipefail

NAMESPACE="${NAMESPACE:-replicated}"
QUERY="${QUERY:-StartTime > '1970-01-01T00:00:00Z'}"

meta=()
if [ "${1:-}" = --local ]; then
  meta=(--grpc-meta xdc-redirection=false)
  shift
fi
context=()
if [ -n "${1:-}" ]; then
  context=(--context "$1")
fi

temporal() {
  kubectl ${context[@]+"${context[@]}"} -n temporal exec deploy/temporal-admintools -- \
    temporal --namespace "$NAMESPACE" ${meta[@]+"${meta[@]}"} "$@"
}

echo "cluster: ${1:-$(kubectl config current-context)}"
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
