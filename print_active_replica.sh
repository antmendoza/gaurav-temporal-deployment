#!/usr/bin/env bash

kubectl -n temporal exec deploy/temporal-admintools -- temporal operator namespace describe --namespace replicated |  grep ReplicationConfig.ActiveClusterName