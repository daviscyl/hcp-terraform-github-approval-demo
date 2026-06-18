# HCP Terraform GitHub Approval Demo

This demo creates a harmless `terraform_data` state change through this flow:

1. GitHub Actions uploads the configuration and creates a normal HCP Terraform run.
2. The workflow publishes the HCP Terraform run link in the job summary and a GitHub deployment.
3. The apply job waits for a required reviewer in the `hcp-terraform-apply` environment.
4. The reviewer opens the HCP Terraform run, reviews the plan, and clicks **Approve and deploy**.
5. GitHub Actions calls HCP Terraform to apply the exact reviewed run ID.

The workflow does not use a speculative `plan_only` run. A speculative plan cannot be applied, so
it would not prove that the reviewer approved the exact run later applied.

## Demo Scope

The Terraform configuration only stores a changing string in HCP Terraform state. It does not
create cloud resources or require a cloud-provider credential.

The repository is intended to be public so the personal GitHub account can use required reviewers
on its environment. No credentials are committed; GitHub stores the HCP Terraform token as secrets.

## Personal HCP Terraform Setup

Use a personal HCP Terraform account whose email is `daviscyl@gmail.com`. The helper scripts refuse
to use any other account or organization email.

1. Keep the personal login separate from the corporate Terraform credential:

   ```bash
   export TF_CLI_CONFIG_FILE="$HOME/.terraform.d/credentials.daviscyl.tfrc.json"
   tenv terraform install
   terraform_bin="$HOME/.tenv/Terraform/$(tr -d '[:space:]' < .terraform-version)/terraform"
   "${terraform_bin}" login app.terraform.io
   ```

2. Create or select a personal HCP Terraform organization with the same email, then set it:

   ```bash
   export HCP_TERRAFORM_ORGANIZATION="<personal-organization>"
   ```

3. Create the remote workspace:

   ```bash
   ./scripts/bootstrap-personal-hcp-workspace.sh
   ```

4. Create the GitHub environment before storing its apply secret:

   ```bash
   ./scripts/configure-github-environment.sh daviscyl/hcp-terraform-github-approval-demo daviscyl
   ```

5. Configure the GitHub Actions variables and secrets:

   ```bash
   ./scripts/configure-personal-hcp-secrets.sh daviscyl/hcp-terraform-github-approval-demo
   ```

The demo uses the same personal token for plan and apply to keep setup small. A production workflow
should use a plan-only HCP Terraform token for the first job and an apply-capable token scoped to the
protected GitHub environment.

The demo permits self-review so its owner can trigger and approve it. For production, configure a
team or a second reviewer and set `prevent_self_review` to `true`.

## Run It

After the workspace, environment, variables, and secrets are configured:

```bash
gh workflow run hcp-terraform-approval-demo.yml \
  --repo daviscyl/hcp-terraform-github-approval-demo \
  --field message="Review this HCP Terraform state change"
```

Open the workflow run and its `hcp-terraform-plan` deployment to reach the HCP Terraform run. The
protected apply job then waits for the required reviewer. Rejecting the GitHub deployment does not
discard the paused HCP Terraform run; discard it from the HCP Terraform run page before starting
another demo run.
