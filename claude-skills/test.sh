#!/usr/bin/env bash
set -euo pipefail

root="$(cd "$(dirname "$0")" && pwd)"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
fails=0

export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.com GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@example.com

hook() {
  local want="$1" got=0
  jq -n --arg c "$2" '{tool_input:{command:$c}}' | "$root/hooks/block-dangerous-git.sh" >/dev/null 2>&1 || got=$?
  [[ "$got" == "$want" ]] || { echo "FAIL hook: want $want got $got: $2"; fails=$((fails + 1)); }
}

check() {
  local name="$1"
  shift
  "$@" >/dev/null 2>&1 || { echo "FAIL: $name"; fails=$((fails + 1)); }
}

wrapper() { "$root/bin/commit-and-push.sh" "$1"; }
refuses() { ! wrapper "$1"; }
synced() { [[ "$(git rev-parse HEAD)" == "$(git --git-dir="$tmp/remote.git" rev-parse feature)" ]]; }

git init -q --bare "$tmp/remote.git"
git init -q "$tmp/repo"
cd "$tmp/repo"
git symbolic-ref HEAD refs/heads/main
git commit -q --allow-empty -m init

for c in "git commit -m x" "git -C . commit -m x" "git -c a=b commit -m x" "git push" "git -C . push"; do hook 2 "$c"; done

git switch -q -c feature
git remote add origin "$tmp/remote.git"

for c in \
  "git reset --hard" "git -C . reset --hard" "git --no-pager reset --hard" "FOO=1 git reset --hard" "git reset HEAD~1 --hard" \
  "git clean -f" "git clean -df" "git clean -xfd" "git clean --force" \
  "git branch -D x" "git -C . branch -D x" \
  "git checkout ." "git checkout -- ." "git checkout HEAD -- ." "git restore ." "git restore -- ." \
  "git push origin main" "git -c a=b push origin main" "git push origin HEAD:main" "git push --all" \
  "git add .env" "git -C . add .env" "git add 'my .env'" "git add a.pem && ls" "git add app.jks" "git add secrets.yml"; do
  hook 2 "$c"
done

for c in \
  "git status" "git reset --soft HEAD~1" "git clean -n" "git branch -d x" \
  "git checkout .github/x" "git checkout feature" "git restore --staged ." "git restore .github/x" \
  "git push origin feature" "git push origin maintenance" "git push --force origin feature" \
  "git add .env.example" "git add config/credentials.yml.enc" "git add secrets.tf" \
  "git commit -m 'rotate credentials docs'" "git add a.txt && git commit -m 'credentials'"; do
  hook 0 "$c"
done

echo a > a.txt
check "first push" wrapper one
check "first push reached remote" synced
check "clean tree is a no-op" wrapper noop

mkdir newdir
echo x > newdir/.env
before="$(git rev-parse HEAD)"
check "secret in new folder refused" refuses secret
check "nothing committed" test "$before" = "$(git rev-parse HEAD)"
git rm -qrf --cached newdir
rm -r newdir

echo b > b.txt
git remote set-url origin "$tmp/missing.git"
check "push failure reported" refuses two
git remote set-url origin "$tmp/remote.git"
check "retry pushes existing commit" wrapper two
check "retry reached remote" synced

[[ "$fails" == 0 ]] && echo "all passed" || exit 1
