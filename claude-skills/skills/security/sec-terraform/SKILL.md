---
name: sec-terraform
description: Terraform security guidance — state protection, secrets handling, IAM least privilege, network exposure, input validation, provider/module pinning, and safe plan/apply for GCP/AWS/provider-agnostic IaC. Use when writing, reviewing, or refactoring .tf files, modules, variables, outputs, or provider/backend config.
---

# Terraform Security

## State
State holds resource attributes in plaintext, including secrets. Treat it as a secret.
- Use an encrypted remote backend (GCS, S3, HCP Terraform) with restricted access and versioning
- Enable locking: GCS locks natively; S3 needs `use_lockfile = true`
- Never commit `*.tfstate`, `*.tfstate.*`, saved plan files, or `*.tfvars` containing secrets

## Secrets
```hcl
# GOOD - never written to state or plan (write-only arguments need Terraform 1.11+)
ephemeral "random_password" "db" {
  length = 32
}

resource "aws_secretsmanager_secret_version" "db" {
  secret_id                = aws_secretsmanager_secret.db.id
  secret_string_wo         = ephemeral.random_password.db.result
  secret_string_wo_version = 1
}

# BAD - plaintext in state; sensitive only hides it in CLI output
output "database_password" {
  value     = random_password.db.result
  sensitive = true
}
```
- Never hardcode credentials in `.tf` files or variable defaults
- Secrets read through regular data sources also land in state; use ephemeral resources, or pass a secret reference the app resolves at runtime

## IAM
- Flag `*` actions or resources, `roles/owner`, `roles/editor`, `allUsers`, and `allAuthenticatedUsers`
- Flag long-lived keys (`google_service_account_key`, `aws_iam_access_key`); use OIDC or workload identity

## Network & Data Exposure
```hcl
variable "allowed_cidrs" {
  type = list(string)
  validation {
    condition = alltrue([
      for c in var.allowed_cidrs :
      try(cidrnetmask(c) != "" && tonumber(split("/", c)[1]) >= 16, false)
    ])
    error_message = "Each entry must be a valid IPv4 CIDR of /16 or narrower."
  }
}
```
- Flag `0.0.0.0/0` or `::/0` on SSH, RDP, or database ports
- Flag public buckets and public database IPs
- Set `prevent_destroy` or `deletion_protection` on stateful resources

## Providers & Modules
- Constrain versions in `required_providers` and commit `.terraform.lock.hcl`
- Pin registry modules to a version and git modules to a commit SHA (`?ref=<sha>`)

## Plan & Apply
- Apply the reviewed plan: `terraform plan -out=tfplan`, then `terraform apply tfplan`. Check it for destroys and replacements.
- Planning untrusted code can execute it (`external` data sources, malicious providers); don't plan fork PRs with cloud credentials
- Avoid `local-exec`; if needed, pass values through `environment`, never interpolated into `command`

## Checks
Run in CI:
```sh
terraform init -backend=false
terraform validate
trivy config .
```
