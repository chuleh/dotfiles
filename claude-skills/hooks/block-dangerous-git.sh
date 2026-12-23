#!/bin/bash

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command')

block() {
  echo "BLOCKED: $1 The user has prevented you from doing this." >&2
  exit 2
}

VALUE="(\"[^\"]*\"|'[^']*'|[^[:space:]]+)"
GIT="git( +(-C|-c|--git-dir|--work-tree|--namespace) +$VALUE| +-[^[:space:]]+)*"
ARGS='([^;&|]* )?'
DOT='\./?([[:space:];&|)]|$)'

runs() {
  echo "$COMMAND" | grep -qE "(^|[;&|(])[[:space:]]*([A-Za-z_][A-Za-z0-9_]*=$VALUE? +)*$GIT +$1"
}

for sub in \
  "reset +$ARGS--hard" \
  "clean +$ARGS(-[a-zA-Z]*f|--force)" \
  "branch +$ARGS-[a-zA-Z]*D" \
  "checkout +$ARGS$DOT" \
  "restore +((-W|--worktree|--|--source=$VALUE|(-s|--source) +$VALUE) +)*$DOT"; do
  if runs "$sub"; then
    block "'$COMMAND' contains a destructive git operation."
  fi
done

secret_match() {
  tr -s "[:space:]\"'" '\n' |
    grep -viE '\.env\.(example|sample|template|dist|defaults)$|\.yml\.enc$' |
    grep -qiE '\.(pem|key|p12|pfx|keystore|jks|kdbx|asc)$|(^|/)id_(rsa|dsa|ecdsa|ed25519)([^a-z]|$)|(^|/)\.env|credentials|client_secret|(^|/)secrets?\.(ya?ml|json|toml|txt)$|service[-_]account.*\.json$'
}

git_target_dir() {
  local dir
  dir=$(echo "$COMMAND" | grep -oE "$GIT" | grep -oE -- "-C +$VALUE" | head -1 | sed -E 's/^-C +//')
  [ -n "$dir" ] || dir=$(echo "$COMMAND" | grep -oE "(^|&&|;) *cd +$VALUE" | head -1 | sed -E 's/.*cd +//')
  dir=$(echo "${dir:-.}" | tr -d "\"';")
  echo "${dir/#\~/$HOME}"
}

if runs "add([[:space:]]|$)" && echo "$COMMAND" | grep -oE "$GIT +add[^;&|]*" | secret_match; then
  block "'$COMMAND' looks like it stages a secret-bearing file (.env, key/cert, credentials)."
fi

if runs "commit([^a-z-]|$)"; then
  GITDIR=$(git_target_dir)
  BRANCH=$(git -C "$GITDIR" symbolic-ref --short HEAD 2>/dev/null)
  if [ "$BRANCH" = "main" ] || [ "$BRANCH" = "master" ]; then
    block "committing directly to '$BRANCH' is not allowed. Create a feature branch first."
  fi
  BASE=HEAD
  git -C "$GITDIR" rev-parse -q --verify HEAD >/dev/null 2>&1 || BASE=--cached
  if git -C "$GITDIR" diff "$BASE" --name-only --diff-filter=d 2>/dev/null | secret_match; then
    block "changed files include a likely secret (matched by filename). Unstage or remove it before committing."
  fi
fi

PUSH="$GIT +push"
if runs "push([^a-z-]|$)"; then
  BRANCH=$(git -C "$(git_target_dir)" symbolic-ref --short HEAD 2>/dev/null)
  if [ "$BRANCH" = "main" ] || [ "$BRANCH" = "master" ]; then
    block "pushing from '$BRANCH' is not allowed. Create a feature branch first."
  fi
  if echo "$COMMAND" | grep -oE "$PUSH[^;&|)]*" | grep -qE "([ :+\"']|refs/heads/)(main|master)([ \"']|$)| --(all|mirror)( |$)"; then
    block "pushing to main or master is not allowed."
  fi
fi

exit 0
