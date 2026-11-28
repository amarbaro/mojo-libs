#!/usr/bin/env bash
# pre-push.sh: repo pre-push gate (.git/hooks/pre-push execs it; the global ~/iTools/git-hooks/pre-push chains to that).
# 1. scripts/rules-check.sh passes. 2. A push to main that changes code under libs/LIB/ (not *.md, not docs/) needs a
# scripts/ci-local.sh receipt for LIB's tree at the pushed commit, for every LIB the runner runs (scripts/ci.sh, no CI-LOCAL).
# Escape: CI_LOCAL_ALLOW=1 git push ... (say why in the next commit). Refusal prints the ci-local command to run.
set -euo pipefail
cd "$(dirname "$0")/.."
z=0000000000000000000000000000000000000000
scripts/rules-check.sh >/dev/null || { scripts/rules-check.sh | grep FAIL >&2; echo "BLOCKED pre-push: scripts/rules-check.sh" >&2; exit 1; }
[ "${CI_LOCAL_ALLOW:-}" = 1 ] && { echo "pre-push: CI_LOCAL_ALLOW=1, ci-local receipts not checked" >&2; exit 0; }
miss=()
while read -r lref lsha rref rsha; do
  [ "$rref" = refs/heads/main ] && [ "$lsha" != "$z" ] || continue
  if [ "$rsha" != "$z" ] && git cat-file -e "$rsha^{commit}" 2>/dev/null; then base=$rsha; else base=$(git rev-list --max-parents=0 "$lsha" | tail -1); fi
  for lib in $(git diff --name-only "$base" "$lsha" -- libs/ | grep -vE '\.md$|^libs/[^/]+/docs/' | cut -d/ -f2 | sort -u); do
    git cat-file -e "$lsha:libs/$lib/scripts/ci.sh" 2>/dev/null || continue
    git cat-file -e "$lsha:libs/$lib/CI-LOCAL" 2>/dev/null && continue
    [ -f ".work/ci-local/$lib.$(git rev-parse "$lsha:libs/$lib").ok" ] || miss+=("$lib")
  done
done
((${#miss[@]} == 0)) && exit 0
echo "BLOCKED pre-push: no runner-shaped local CI receipt for: ${miss[*]}" >&2
echo "  run: scripts/ci-local.sh ${miss[*]}   (escape: CI_LOCAL_ALLOW=1, reason in a commit)" >&2
exit 1
