#!/usr/bin/env bash
# Prints which cluster is active for the replicated namespace.
#   ./print_active_replica.sh          ask the cluster of the current kubectl context
#   ./print_active_replica.sh aws|gcp  ask that cluster
set -euo pipefail

export AWS_PROFILE="${AWS_PROFILE:-temporal-euw3}"
AWS_CONTEXT="${AWS_CONTEXT:-arn:aws:eks:eu-west-3:238858505976:cluster/temporal-dev-antonio}"
GCP_CONTEXT="${GCP_CONTEXT:-gke_dse-demos_europe-west1_temporal-dev-antonio}"

kubectl -n temporal exec deploy/temporal-admintools -- temporal operator namespace describe --namespace replicated |  grep ReplicationConfig.ActiveClusterName