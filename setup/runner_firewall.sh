#!/usr/bin/env bash
# Opens or closes the database firewall for the machine running this workflow.
# Usage: runner_firewall.sh open|close
#
# GitHub-hosted runners are not always in Azure, so the server option "Allow
# Azure services" does not cover all of them.
set -euo pipefail

: "${AZURE_SQL_SERVER:?}" "${AZURE_SQL_RESOURCE_GROUP:?}" "${GITHUB_RUN_ID:?}" "${GITHUB_RUN_ATTEMPT:?}"
rule="github-run-$GITHUB_RUN_ID-$GITHUB_RUN_ATTEMPT"
target=(--resource-group "$AZURE_SQL_RESOURCE_GROUP" --server "${AZURE_SQL_SERVER%%.*}" --name "$rule")

case "${1:-}" in
  open)
    address=$(curl --fail --silent --show-error --retry 3 --max-time 20 https://checkip.amazonaws.com)
    if [[ ! "$address" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]]; then
      echo "Could not read the address of this machine" >&2
      exit 1
    fi
    az sql server firewall-rule create "${target[@]}" \
      --start-ip-address "$address" --end-ip-address "$address" --output none
    echo "Opened $rule"
    ;;
  close)
    az sql server firewall-rule delete "${target[@]}" --output none
    echo "Closed $rule"
    ;;
  *)
    echo "Usage: $0 open|close" >&2
    exit 2
    ;;
esac
