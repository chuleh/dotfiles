#!/usr/bin/env bash
set -euo pipefail

if [[ $# -lt 1 ]]; then
  echo "usage: commit-and-push.sh <commit-message>" >&2
  exit 2
fi

msg="$1"

if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "error: not inside a git repository" >&2
  exit 1
fi

branch="$(git branch --show-current)"
if [[ -z "$branch" ]]; then
  echo "error: detached HEAD — refusing to push" >&2
  exit 1
fi

if [[ "$branch" == "main" || "$branch" == "master" ]]; then
  echo "error: refusing to commit/push directly to $branch" >&2
  exit 1
fi

if [[ -n "$(git status --porcelain)" ]]; then
  git add -A
  if ! echo '{"tool_input":{"command":"git commit"}}' | "$(dirname "$0")/../hooks/block-dangerous-git.sh"; then
    echo "error: refusing to commit. Changes are staged; unstage, delete, or .gitignore the secret." >&2
    exit 1
  fi
  git commit -m "$msg"
elif [[ "$(git rev-list --count '@{u}..HEAD' 2>/dev/null)" == "0" ]]; then
  echo "nothing to commit or push"
  exit 0
fi

if git rev-parse --abbrev-ref --symbolic-full-name '@{u}' >/dev/null 2>&1; then
  git push origin "$branch"
else
  git push -u origin "$branch"
fi
