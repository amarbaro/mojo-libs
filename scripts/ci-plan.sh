#!/usr/bin/env bash
# ci-plan.sh [BASE]: JSON array of the libraries whose CI must run: the ones with changes under libs/<name>/ since BASE plus every
# library that depends on one of them (deps.tsv, transitively). No BASE, an unknown BASE, or a change outside libs/ (scripts/,
# .github/, deps.tsv, ...): every library. Docs-only root changes (README.md, docs/, CHANGELOG.md): none.
set -euo pipefail
cd "$(dirname "$0")/.."
base=${1:-}
all=$(ls libs)
if [ -z "$base" ] || [[ $base =~ ^0+$ ]] || ! git cat-file -e "$base^{commit}" 2>/dev/null; then
  changed=$all
else
  files=$(git diff --name-only "$base" HEAD)
  if grep -qvE '^(libs/|README\.md$|docs/|CHANGELOG\.md$|$)' <<<"$files"; then changed=$all
  else changed=$(grep '^libs/' <<<"$files" | cut -d/ -f2 | sort -u || true); fi
fi
sel=" $(echo $changed) "
grew=1
while [ $grew = 1 ]; do
  grew=0
  while IFS=$'\t' read -r l deps; do
    [[ -z $l || $l == \#* || $sel == *" $l "* ]] && continue
    for d in $deps; do
      if [[ $sel == *" $d "* ]]; then sel+="$l "; grew=1; break; fi
    done
  done < deps.tsv
done
# A runner can only run a library that has scripts/ci.sh and no CI-LOCAL file (its first line says why: a local checkout,
# a GPU). Each one left out is named on stderr, so the plan never passes one silently.
run=()
for l in $(printf '%s\n' $sel | sort -u); do
  if [ ! -f "libs/$l/scripts/ci.sh" ]; then echo "skip $l: no scripts/ci.sh" >&2
  elif [ -f "libs/$l/CI-LOCAL" ]; then echo "skip $l: $(head -1 "libs/$l/CI-LOCAL")" >&2
  else run+=("$l"); fi
done
{ printf '%s\n' "${run[@]}" | grep . || true; } | jq -R . | jq -sc .
