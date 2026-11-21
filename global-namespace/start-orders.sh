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
for i in $(seq 1 "$COUNT"); do
  id="$prefix-$i"
  kubectl ${context[@]+"${context[@]}"} -n temporal exec deploy/temporal-admintools -- \
    temporal workflow start --namespace "$NAMESPACE" --task-queue "$TASK_QUEUE" \
      --type OrderWorkflow --workflow-id "$id" --input "\"$id\"" >/dev/null
  echo "started $id"
done

echo
echo "results: temporal workflow result --namespace $NAMESPACE --workflow-id $prefix-1"
