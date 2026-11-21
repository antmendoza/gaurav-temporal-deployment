#!/usr/bin/env bash
# Starts OrderWorkflows (three ~2 s activities each, see demo/README.md) through the cluster's
# admintools pod, so it works without reaching the frontend from the laptop.
#
#   global-namespace/start-orders.sh [kube-context]
#
# COUNT (default 10), NAMESPACE (replicated) and TASK_QUEUE (replicated-demo) are read from the env.
# A start sent to the passive cluster is forwarded to the active one.
set -euo pipefail

COUNT="${COUNT:-10}"
NAMESPACE="${NAMESPACE:-replicated}"
TASK_QUEUE="${TASK_QUEUE:-replicated-demo}"

context=()
if [ -n "${1:-}" ]; then
  context=(--context "$1")
fi

prefix="order-$(date +%s)"
# One exec, all starts in parallel inside the pod.
kubectl ${context[@]+"${context[@]}"} -n temporal exec deploy/temporal-admintools -- sh -c '
  ns=$1 tq=$2 prefix=$3 count=$4
  i=1
  while [ "$i" -le "$count" ]; do
    id="$prefix-$i"
    (
      if out=$(temporal workflow start --namespace "$ns" --task-queue "$tq" \
          --type OrderWorkflow --workflow-id "$id" --input "\"$id\"" 2>&1); then
        echo "started $id"
      else
        echo "failed $id: $out"
      fi
    ) &
    i=$((i + 1))
  done
  wait
' sh "$NAMESPACE" "$TASK_QUEUE" "$prefix" "$COUNT"

echo
echo "results: temporal workflow result --namespace $NAMESPACE --workflow-id $prefix-1"
