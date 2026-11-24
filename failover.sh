#!/usr/bin/env bash
# Makes aws or gcp the active cluster for the replicated namespace, through the current kubectl
# context's admintools pod.
#   ./failover.sh aws|gcp
set -euo pipefail

case "${1:-}" in
  aws|gcp) ;;
  *) echo "usage: $0 aws|gcp" >&2; exit 2 ;;
esac

kubectl -n temporal exec deploy/temporal-admintools -- \
  temporal operator namespace update --namespace replicated --active-cluster "$1"


./print_active_replica.sh

./worker-logs.sh