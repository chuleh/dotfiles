---
name: sec-github-actions
description: GitHub Actions security guidance — secrets handling, pinning actions to commit SHAs, OIDC over static credentials, minimal permissions, and dangerous-pattern avoidance. Use when creating, editing, or reviewing workflow YAML under .github/workflows, or composite and reusable actions (action.yml, action.yaml, .github/actions).
---

# GitHub Actions Security

## Secrets Management
- **Use OIDC for cloud access**, not static credentials; use GitHub Secrets for everything else
- Never log secrets (even masked, avoid `echo` with secrets)
- Use environment-specific secrets
- Warn if using a secret over 90 days old. If user ACKs move on

## Workflow Security
```yaml
# GOOD - read-only by default
permissions:
  contents: read

jobs:
  deploy:
    runs-on: ubuntu-24.04
    timeout-minutes: 15
    # Grant extra scopes only on the job that needs them
    permissions:
      contents: read
      id-token: write
    # Use environment protection rules for production
    environment:
      name: production
      url: https://example.com
    steps:
      # Pin actions to commit SHA, not tags
      - uses: actions/checkout@d23441a48e516b6c34aea4fa41551a30e30af803  # v6.1.0
        with:
          persist-credentials: false
```
- Set `timeout-minutes` on every job; the default is 6 hours
- Never use persistent self-hosted runners on public repos: a fork PR can run arbitrary code on them

## Script Injection
`${{ }}` is pasted into the script as raw text before the shell runs, so a PR title can execute commands. Pass untrusted values through `env:` and quote them:
```yaml
# GOOD
- env:
    PR_TITLE: ${{ github.event.pull_request.title }}
  run: echo "$PR_TITLE"

# BAD - script injection
- run: echo "${{ github.event.pull_request.title }}"
```
Untrusted values include PR, issue, comment, and review text, commit messages, author names, and branch names (`github.head_ref`). The same applies to `script:` in `actions/github-script`; read `process.env` there.

## Third-Party Actions
- Audit third-party actions before use
- Prefer official actions from verified creators
- Review action source code for sensitive operations

## Anti-Patterns to Avoid
- `pull_request_target` with untrusted code execution
- Checking out PR code with write permissions
- Privileged `issue_comment` or `pull_request_review` jobs that don't first check `author_association` (`OWNER`, `MEMBER`, `COLLABORATOR`)
- Using `${{ github.token }}` without permission restrictions
- Disabling security features (code scanning, Dependabot)
