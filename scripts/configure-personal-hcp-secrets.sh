#!/usr/bin/env bash

set -euo pipefail

readonly expected_email="daviscyl@gmail.com"
readonly api_base_url="https://app.terraform.io/api/v2"
readonly workspace_name="github-hcp-terraform-approval-demo"
readonly environment_name="hcp-terraform-apply"
readonly credentials_file="${TF_CLI_CONFIG_FILE:-${HOME}/.terraform.d/credentials.tfrc.json}"
readonly repository="${1:-$(gh repo view --json nameWithOwner --jq '.nameWithOwner')}"

if [[ -z "${HCP_TERRAFORM_ORGANIZATION:-}" ]]; then
  printf 'Set HCP_TERRAFORM_ORGANIZATION to a personal HCP Terraform organization name.\n' >&2
  exit 1
fi

if [[ ! -f "${credentials_file}" ]]; then
  printf 'No Terraform credentials file found at %s.\n' "${credentials_file}" >&2
  exit 1
fi

token="$(jq -r '.credentials["app.terraform.io"].token // empty' "${credentials_file}")"

if [[ -z "${token}" ]]; then
  printf 'No app.terraform.io token is configured in %s.\n' "${credentials_file}" >&2
  exit 1
fi

account="$(curl --fail --silent --show-error \
  --header "Authorization: Bearer ${token}" \
  --header 'Content-Type: application/vnd.api+json' \
  "${api_base_url}/account/details")"
account_email="$(jq -r '.data.attributes.email // empty' <<<"${account}")"

if [[ "${account_email}" != "${expected_email}" ]]; then
  printf 'Refusing to upload a token for HCP Terraform account %s; expected %s.\n' \
    "${account_email:-unknown}" "${expected_email}" >&2
  exit 1
fi

organization="$(curl --fail --silent --show-error \
  --header "Authorization: Bearer ${token}" \
  --header 'Content-Type: application/vnd.api+json' \
  "${api_base_url}/organizations/${HCP_TERRAFORM_ORGANIZATION}")"
organization_email="$(jq -r '.data.attributes.email // empty' <<<"${organization}")"

if [[ "${organization_email}" != "${expected_email}" ]]; then
  printf 'Refusing to configure %s; its HCP Terraform organization email is %s.\n' \
    "${repository}" "${organization_email:-unknown}" >&2
  exit 1
fi

if ! gh api "repos/${repository}/environments/${environment_name}" >/dev/null; then
  printf 'Create the GitHub environment before setting its apply secret:\n' >&2
  printf './scripts/configure-github-environment.sh %s daviscyl\n' "${repository}" >&2
  exit 1
fi

gh variable set HCP_TERRAFORM_ORGANIZATION \
  --repo "${repository}" \
  --body "${HCP_TERRAFORM_ORGANIZATION}"
gh variable set HCP_TERRAFORM_WORKSPACE \
  --repo "${repository}" \
  --body "${workspace_name}"
gh secret set HCP_TERRAFORM_PLAN_TOKEN \
  --repo "${repository}" \
  --body "${token}"
gh secret set HCP_TERRAFORM_APPLY_TOKEN \
  --repo "${repository}" \
  --env "${environment_name}" \
  --body "${token}"

printf 'Configured HCP Terraform variables and secrets on %s.\n' "${repository}"
