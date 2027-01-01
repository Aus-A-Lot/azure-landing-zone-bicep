#!/usr/bin/env bash
# Preview or deploy one or more parts of the landing zone.
# The pipeline uses this, and it works the same from a laptop.
#
#   ./scripts/deploy.sh preview connectivity
#   ./scripts/deploy.sh deploy management-groups policy

set -euo pipefail

location='eastus2'
root_group='mg-seallamas'

usage() {
  echo "Usage: $0 preview|deploy <part> [<part> ...]" >&2
  echo "Parts: management-groups pipeline-identities policy logging connectivity orders-dev orders-test orders-prod payroll-dev" >&2
  exit 2
}

[[ $# -ge 2 ]] || usage
action=$1
shift
[[ $action == preview || $action == deploy ]] || usage

cd "$(dirname "$0")/.."

for part in "$@"; do
  case $part in
    management-groups | pipeline-identities | policy)
      target=(mg)
      where=(--management-group-id "$root_group" --location "$location")
      params="platform/$part/main.bicepparam"
      ;;
    logging | connectivity)
      target=(sub)
      where=(--location "$location")
      params="platform/$part/main.bicepparam"
      ;;
    orders-dev | orders-test | orders-prod | payroll-dev)
      target=(sub)
      where=(--location "$location")
      params="workloads/${part%-*}/${part##*-}.bicepparam"
      ;;
    *)
      echo "Unknown part: $part" >&2
      usage
      ;;
  esac

  echo "== $action $part"

  if [[ $action == preview ]]; then
    # ProviderNoRbac lets a read-only identity run this. Only resource IDs are
    # shown, because logs on a public repo are public too.
    az deployment "${target[@]}" what-if "${where[@]}" \
      --parameters "$params" \
      --validation-level ProviderNoRbac \
      --result-format ResourceIdOnly
  else
    # A last check with the identity that's about to make the change.
    az deployment "${target[@]}" what-if "${where[@]}" \
      --parameters "$params" \
      --result-format ResourceIdOnly

    az deployment "${target[@]}" create "${where[@]}" \
      --name "$part-${GITHUB_RUN_ID:-manual}-${GITHUB_RUN_ATTEMPT:-1}" \
      --parameters "$params" \
      --output none
  fi
done
