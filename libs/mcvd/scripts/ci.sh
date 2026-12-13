#!/usr/bin/env bash
# mcvd CI entry point, same on a GitHub runner and a local tree: build the daemon and the test client, then (only
# where the SigLIP/det models and a GPU are present) the serialized parity proof in tests/serial.sh.
# MOJO=path overrides the compiler; otherwise the sibling cv venv's mojo is used (same discovery as serial.sh).
# Ends with "PASS n/m" (or "FAIL k/m"): the README checks badge parses that line.
set -euo pipefail
cd "$(dirname "$0")/.."; D=$PWD; L=$(realpath "$D/.."); G=$L/gpunet
mkdir -p .work
MOJO=${MOJO:-}
[ -n "$MOJO" ] || for c in "$L/cv/.venv/bin/mojo" "$HOME/Projects/mojo/mojo-libs/libs/cv/.venv/bin/mojo" "$D/.venv/bin/mojo"; do [ -x "$c" ] && { MOJO=$c; break; }; done
[ -n "$MOJO" ] || { echo "FAIL setup: no mojo compiler (set MOJO)"; exit 1; }
echo "compiler: $MOJO ($($MOJO --version 2>&1 | head -1))"
INC="-I $D/src -I $G/src -I $L/mmap/src -I $L/posix/src -I $L/msgpack/src"
for r in gpunet mmap posix msgpack; do [ -d "$L/$r/src" ] || { echo "FAIL setup: sibling libs/$r missing (ci runs in the monorepo tree)"; exit 1; }; done
n=0; okc=0
gate() { n=$((n + 1)); local name=$1; shift; if "$@"; then okc=$((okc + 1)); echo "ok $name"; else echo "FAIL $name"; echo "FAIL $((n - okc))/$n"; exit 1; fi; }
gate build-daemon "$MOJO" build $INC --target-accelerator gfx1100 src/serve.mojo -o .work/mcvd-ci-daemon
gate build-client "$MOJO" build $INC tests/mcvc.mojo -o .work/mcvd-ci-client
TEXT=${MODEL_TEXT:-$HOME/Models/siglip-base-patch16-224-onnx/onnx/model.onnx}
DET=${MODEL_DET:-$HOME/Models/deep-live-cam-models/buffalo_l/buffalo_l/det_10g.onnx}
if [ -f "$TEXT" ] && [ -f "$DET" ]; then
  gate serial env MOJO="$MOJO" MODEL_TEXT="$TEXT" MODEL_DET="$DET" bash tests/serial.sh
else
  echo "skip serial: models absent (\$MODEL_TEXT/\$MODEL_DET not found), build gates only"
fi
echo "PASS $okc/$n"
echo "PASS ci"
