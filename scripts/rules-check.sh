#!/usr/bin/env bash
# rules-check.sh: docs/rules.md is checked, not only read. Every rule bullet ends in `[check: X]` (X = `lint:<id>` run here,
# or a repo/iTools path that must exist) or `[judgment]` (no mechanical check yet; counted, so the number shows). Then every
# lint a rule names runs on the tree. Prints `ok`/`FAIL` per item and `PASS rules-check: n rules, c checked, j judgment`.
set -euo pipefail
cd "$(dirname "$0")/.."
bad=0; n=0; c=0; j=0; lints=()
fail() { echo "FAIL rules-check: $*"; bad=1; }
# one rule = a `- ` line plus its indented continuation lines
while IFS= read -r -d $'\x1e' r; do
  [ -n "$r" ] || continue
  n=$((n + 1))
  if [[ $r == *"[judgment]"* ]]; then j=$((j + 1))
  elif [[ $r =~ \[check:\ ([^]]+)\] ]]; then
    c=$((c + 1))
    for x in ${BASH_REMATCH[1]//,/ }; do
      case $x in lint:*) lints+=("${x#lint:}");; *) [ -e "${x/#\~/$HOME}" ] || fail "rule $n names $x, which does not exist";; esac
    done
  else fail "rule $n has neither [check: ...] nor [judgment]: ${r:0:90}"; fi
done < <(awk '/^- /{if (r) printf "%s\x1e", r; r=$0; next} /^  /{if (r) r=r" "$0; next} END{if (r) printf "%s\x1e", r}' docs/rules.md)

hits() { [ -z "$2" ] && echo "ok lint:$1" || { printf '%s\n' "$2" | head -5; fail "lint:$1"; }; }
for l in $(printf '%s\n' "${lints[@]}" | sort -u); do
  case $l in
    root-from-git)  # a script finds its root from dirname "$0"; `git -C <dir> rev-parse --show-toplevel` (same-tree checks) is fine
      hits $l "$(grep -rnE 'rev-parse --show-toplevel' libs/*/scripts libs/*/tests --include='*.sh' 2>/dev/null | grep -v 'git -C' || true)";;
    no-vendored-sibling)  # libs/A/src/B where libs/B ships src/B: a copy of a sibling
      h=""; for d in libs/*/src/*/; do a=${d#libs/}; a=${a%%/*}; b=$(basename "$d")
        [ "$a" != "$b" ] && [ -d "libs/$b/src/$b" ] && h+="$d"$'\n'; done; hits $l "${h%$'\n'}";;
    python-patch-pin)  # an oracle interpreter is pinned to a patch release, never a minor
      h=$(for f in libs/*/.python-version; do grep -qxE '[0-9]+\.[0-9]+\.[0-9]+' "$f" || echo "$f: $(head -1 "$f")"; done
          grep -rnE 'uv python find [0-9]+\.[0-9]+([^.0-9]|$)' libs/*/scripts 2>/dev/null || true); hits $l "$h";;
    oracle-venv-inputs)  # an oracle runs on sys.executable and reads repo inputs, never the system python3 or system fonts
      hits $l "$(grep -rnE "(run|Popen|check_output|call)\(\[[\"']python3[\"']|/usr/share/fonts" libs/*/tests libs/*/tools --include='*.py' 2>/dev/null || true)";;
    *) fail "unknown lint:$l";;
  esac
done
[ $bad = 0 ] || exit 1
echo "PASS rules-check: $n rules, $c checked, $j judgment"
