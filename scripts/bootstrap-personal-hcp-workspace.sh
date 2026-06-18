#!/usr/bin/env bash

set -euo pipefail

readonly expected_email="daviscyl@gmail.com"
readonly api_base_url="https://app.terraform.io/api/v2"
readonly workspace_name="github-hcp-terraform-approval-demo"
readonly credentials_file="${TF_CLI_CONFIG_FILE:-${HOME}/.terraform.d/credentials.tfrc.json}"
project_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
readonly project_root
terraform_version="$(tr -d '[:space:]' < "${project_root}/.terraform-version")"
readonly terraform_version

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
  printf 'Refusing to use HCP Terraform account %s; expected %s.\n' \
    "${account_email:-unknown}" "${expected_email}" >&2
  exit 1
fi

organization="$(curl --fail --silent --show-error \
  --header "Authorization: Bearer ${token}" \
  --header 'Content-Type: application/vnd.api+json' \
  "${api_base_url}/organizations/${HCP_TERRAFORM_ORGANIZATION}")"
organization_email="$(jq -r '.data.attributes.email // empty' <<<"${organization}")"

if [[ "${organization_email}" != "${expected_email}" ]]; then
  printf 'Refusing to use HCP Terraform organization %s; its email is %s.\n' \
    "${HCP_TERRAFORM_ORGANIZATION}" "${organization_email:-unknown}" >&2
  exit 1
fi

workspace_url="${api_base_url}/organizations/${HCP_TERRAFORM_ORGANIZATION}/workspaces/${workspace_name}"

if workspace="$(curl --fail --silent --show-error \
  --header "Authorization: Bearer ${token}" \
  --header 'Content-Type: application/vnd.api+json' \
  "${workspace_url}" 2>/dev/null)"; then
  workspace_id="$(jq -r '.data.id' <<<"${workspace}")"
  auto_apply="$(jq -r '.data.attributes["auto-apply"]' <<<"${workspace}")"
  execution_mode="$(jq -r '.data.attributes["execution-mode"]' <<<"${workspace}")"
  workspace_terraform_version="$(jq -r '.data.attributes["terraform-version"]' <<<"${workspace}")"

  if [[ "${execution_mode}" != "remote" ]]; then
    printf 'Workspace %s must use remote execution, but uses %s.\n' \
      "${workspace_name}" "${execution_mode}" >&2
    exit 1
  fi

  if [[ "${auto_apply}" != "false" || "${workspace_terraform_version}" != "${terraform_version}" ]]; then
    payload="$(jq -n --arg terraform_version "${terraform_version}" '{
      data: {
        type: "workspaces",
        attributes: {
          "auto-apply": false,
          "terraform-version": $terraform_version
        }
      }
    }')"
    workspace="$(curl --fail --silent --show-error \
      --request PATCH \
      --header "Authorization: Bearer ${token}" \
      --header 'Content-Type: application/vnd.api+json' \
      --data "${payload}" \
      "${api_base_url}/workspaces/${workspace_id}")"
    printf 'Updated existing HCP Terraform workspace to require approval and Terraform %s.\n' \
      "${terraform_version}"
  fi

  printf 'HCP Terraform workspace is ready: %s\n' \
    "$(jq -r '.data.links."self-html" // .data.links.self // "unknown"' <<<"${workspace}")"
  exit 0
fi

payload="$(jq -n \
  --arg name "${workspace_name}" \
  --arg terraform_version "${terraform_version}" \
  '{
    data: {
      type: "workspaces",
      attributes: {
        name: $name,
        "auto-apply": false,
        "execution-mode": "remote",
        "terraform-version": $terraform_version
      }
    }
  }')"

workspace="$(curl --fail --silent --show-error \
  --request POST \
  --header "Authorization: Bearer ${token}" \
  --header 'Content-Type: application/vnd.api+json' \
  --data "${payload}" \
  "${api_base_url}/organizations/${HCP_TERRAFORM_ORGANIZATION}/workspaces")"

printf 'Created HCP Terraform workspace: %s\n' \
  "$(jq -r '.data.links."self-html" // .data.links.self // "unknown"' <<<"${workspace}")"
