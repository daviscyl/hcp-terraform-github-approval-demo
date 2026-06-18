#!/usr/bin/env bash

set -euo pipefail

readonly environment_name="hcp-terraform-apply"
readonly repository="${1:-$(gh repo view --json nameWithOwner --jq '.nameWithOwner')}"
readonly reviewer_login="${2:-daviscyl}"
reviewer_id="$(gh api "users/${reviewer_login}" --jq '.id')"
readonly reviewer_id

payload="$(jq -n --argjson reviewer_id "${reviewer_id}" '{
  prevent_self_review: false,
  reviewers: [
    {
      type: "User",
      id: $reviewer_id
    }
  ],
  wait_timer: 0
}')"

printf '%s' "${payload}" | gh api \
  --method PUT \
  "repos/${repository}/environments/${environment_name}" \
  --input -

printf 'Configured %s on %s with %s as the required reviewer.\n' \
  "${environment_name}" "${repository}" "${reviewer_login}"
