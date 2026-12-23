---
name: sec-pre-commit
description: Set up security-focused pre-commit hooks (secret scanning plus IaC/code scanners) in the current repo using the pre-commit framework. Use when the user wants commit-time secret detection, to add gitleaks/trivy/tfsec/checkov/bandit/hadolint/zizmor hooks, set up pre-commit, or shift security scanning left.
---

# Security Pre-Commit Hooks

Set up commit-time security scanning with the `pre-commit` framework (https://pre-commit.com). Always install secret scanning; add the rest only for stacks present in the repo.

## 1. Check the repo

- **Existing setup:** if `.pre-commit-config.yaml` exists, merge into it; never overwrite it. If `git config core.hooksPath` prints a value (Husky sets it), stop and ask: `pre-commit install` refuses to run while it is set.
- **Tools:** `pre-commit` and `gitleaks` must be on PATH. The Terraform and Kubernetes hooks also need `trivy`; the Docker hook needs a running Docker daemon. On macOS: `brew install pre-commit gitleaks trivy`.
- **Stacks:**
  - `*.tf` -> `terraform_trivy`
  - `*.py` -> `bandit`
  - `Dockerfile*` -> `hadolint`
  - Kubernetes manifests or Helm charts -> `trivy-kubernetes`
  - `.github/workflows/*` -> `zizmor`

## 2. Confirm

Tell the user which hooks you will add, why, and which tools need installing. Wait for their OK.

## 3. Write `.pre-commit-config.yaml`

Always include the baseline. Delete the stack blocks that don't apply.

```yaml
repos:
  # Baseline
  - repo: https://github.com/gitleaks/gitleaks
    rev: 83d9cd684c87d95d656c1458ef04895a7f1cbd8e  # v8.30.1
    hooks:
      - id: gitleaks
  - repo: https://github.com/pre-commit/pre-commit-hooks
    rev: 3e8a8703264a2f4a69428a0aa4dcb512790b2c8c  # v6.0.0
    hooks:
      - id: detect-private-key
  # Terraform
  - repo: https://github.com/antonbabenko/pre-commit-terraform
    rev: 52c56ec8f239981bed34adb0ef9bfc07d80639df  # v1.110.0
    hooks:
      - id: terraform_trivy
  # Python
  - repo: https://github.com/PyCQA/bandit
    rev: 92ae8b82fb422a639f0ed8d99e96cea769594e08  # 1.9.4
    hooks:
      - id: bandit
  # Docker: local hook, because upstream's hadolint-docker uses an untagged image
  - repo: local
    hooks:
      - id: hadolint
        name: hadolint
        language: docker_image
        types: [dockerfile]
        entry: ghcr.io/hadolint/hadolint:v2.17.0@sha256:fcfb13bca1f605f3eb57d6afe57feb3451d1d4cbdfee1d3bdeeb3e7275b0f569 hadolint
  # Kubernetes and Helm: Trivy finds manifests and renders charts itself
  - repo: local
    hooks:
      - id: trivy-kubernetes
        name: trivy (kubernetes, helm)
        language: system
        files: \.(ya?ml|tpl)$
        pass_filenames: false
        entry: trivy config --exit-code 1 --severity HIGH,CRITICAL --misconfig-scanners kubernetes,helm .
  # GitHub Actions
  - repo: https://github.com/zizmorcore/zizmor-pre-commit
    rev: c7d31dc612dffdd4d3b2f2b88b9660d3ab057ee8  # v1.33.1
    hooks:
      - id: zizmor
```

- **Bandit:** add `args: ["-c", "pyproject.toml"]` only if that file has a `[tool.bandit]` section; a missing file is an error.
- **Pins:** tags can be moved, so keep every `rev` a full commit SHA. Update SHAs and the hadolint digest by hand; `pre-commit autoupdate --freeze` can pick an older release. Trivy runs whatever version is installed, so pin it in CI.

## 4. Install and scan

```bash
pre-commit install
pre-commit run --all-files
gitleaks git --redact .
```

The last command is required: the gitleaks hook only scans staged changes, so `--all-files` does not find secrets that are already committed.

Triage findings with the user. If a real secret was committed, stop and tell them to:
1. **Revoke and rotate it now.** Treat it as compromised, even in a private repo.
2. Then decide whether to rewrite history. That alone is not a fix: clones, forks, and caches keep the old commits.

## 5. Verify

- [ ] Existing hooks are still in `.pre-commit-config.yaml`
- [ ] Every remote `rev` is a commit SHA, and the hadolint image has a digest
- [ ] Only stacks present in the repo have scanners
- [ ] `pre-commit install` succeeded
- [ ] The `--all-files` run and the history scan both completed, and findings are triaged

Hooks can be bypassed with `git commit --no-verify`, so run the same scanners in CI.
