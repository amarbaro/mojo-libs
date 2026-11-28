#!/usr/bin/env bash
# ci-local.sh LIB...: run libs/LIB/scripts/ci.sh the way the GitHub runner meets it, then write a receipt the pre-push gate reads.
# Fresh worktree at HEAD (no untracked files, no build/ or .venv), and inside bwrap: no GPU (/dev/dri, /dev/kfd, /sys/class/kfd
# hidden), no system fonts (/usr/share/fonts empty), no ~/iTools on PATH, CI=true. The verdict is ci.sh's own exit code and a
# last `PASS` line, never a wrapper's. Receipt: .work/ci-local/LIB.<tree hash of libs/LIB at HEAD>.ok, holding the log tail.
# Commit first: the worktree sees HEAD only. Prints `PASS ci-local LIB` or `FAIL ci-local LIB: <reason>`; exit 1 on any FAIL.
set -euo pipefail
cd "$(dirname "$0")/.."; root=$PWD
(($#)) || { echo "FAIL ci-local: usage: scripts/ci-local.sh LIB..."; exit 2; }
command -v bwrap >/dev/null || { echo "FAIL ci-local: bwrap missing"; exit 1; }
[ -z "$(git status --porcelain -- "${@/#/libs/}")" ] || echo "warn: uncommitted changes under libs/$*: the run sees HEAD, not them"
mkdir -p .work/ci-local
wt=$root/.work/ci-local/wt
git worktree remove --force "$wt" 2>/dev/null || rm -rf "$wt"
git worktree add -q --detach "$wt" HEAD
trap 'git -C "$root" worktree remove --force "$wt" 2>/dev/null || true' EXIT
path=$(tr ':' '\n' <<<"$PATH" | grep -v iTools | paste -sd:)
bad=0
for lib in "$@"; do
  [ -f "libs/$lib/scripts/ci.sh" ] || { echo "FAIL ci-local $lib: no libs/$lib/scripts/ci.sh"; bad=1; continue; }
  tree=$(git rev-parse "HEAD:libs/$lib")
  log=.work/ci-local/$lib.log
  rc=0
  (cd "$wt/libs/$lib" && CI=true PATH="$path" bwrap --dev-bind / / --tmpfs /dev/dri --bind /dev/null /dev/kfd \
     --tmpfs /sys/class/kfd --tmpfs /usr/share/fonts bash scripts/ci.sh) > "$log" 2>&1 || rc=$?
  last=$(grep -v '^\s*$' "$log" | tail -1 || true)
  if [ $rc = 0 ] && [[ $last == PASS* ]]; then
    { echo "head $(git rev-parse HEAD)"; tail -5 "$log"; } > ".work/ci-local/$lib.$tree.ok"
    echo "PASS ci-local $lib (receipt $lib.${tree:0:8})"
  else
    grep -v '^PASS ' "$log" | tail -8 || true
    echo "FAIL ci-local $lib: ci.sh exit $rc, last line: ${last:0:120} (log $log)"; bad=1
  fi
done
exit $bad
