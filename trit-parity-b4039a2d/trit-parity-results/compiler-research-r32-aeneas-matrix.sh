#!/usr/bin/env bash
set -uo pipefail
TC=/mnt/e/tmp/trit-parity-tools-20261222/rustup/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu
export LD_LIBRARY_PATH="$TC/lib"
export OPAMROOT=/tmp/trit-parity-tools-20261222/opamroot
A=/tmp/trit-parity-tools-20261222/aeneas-build/aeneas/src/_build/default/main.exe
ART=/mnt/f/r32-work-20261226/logs/wsl-charon/artifacts
OUT=/mnt/f/r32-work-20261226/logs/wsl-aeneas-matrix
mkdir -p "$OUT"
SUM="$OUT/matrix-summary.log"
: > "$SUM"
run_one() {
  TAG=$1; SRC=$2; shift 2
  D="/tmp/r32-aeneas-mx-$TAG"
  if [ -e "$D" ]; then echo "DUP_DIR $D" >> "$SUM"; return; fi
  mkdir -p "$D"
  cp "$SRC" "$D/input.llbc"
  (cd "$D" && "$A" "$@" -backend lean -no-progress-bar input.llbc) > "$D/run.log" 2>&1
  RC=$?
  cp "$D/run.log" "$OUT/$TAG.log"
  ctx_err=$(grep -c "Could not match the contexts" "$D/run.log" || true)
  found_files=$(find "$D" -name "Funs*.lean" | wc -l)
  has_and=$(grep -rl "def and_assign\|theorem and_assign" "$D" --include="*.lean" 2>/dev/null | wc -l)
  has_err_warn=$(grep -c "Could not translate the body of function" "$D/run.log" || true)
  echo "TAG=$TAG EXIT=$RC ctx_err=$ctx_err fun_files=$found_files has_and_lean=$has_and untranslated_body_warn=$has_err_warn FLAGS=$*" >> "$SUM"
  if [ "$found_files" -gt 0 ]; then
    mkdir -p "$OUT/gen-$TAG"
    find "$D" -name "*.lean" -exec cp {} "$OUT/gen-$TAG/" \;
  fi
}
for ART_NAME in llbc_preset_aeneas llbc_old_defaults llbc_raw_mir ullbc_preset_aeneas; do
  run_one "${ART_NAME}__base" "$ART/$ART_NAME.llbc"
  run_one "${ART_NAME}__no_loop_rec" "$ART/$ART_NAME.llbc" -loops-no-rec
  run_one "${ART_NAME}__eval_drops" "$ART/$ART_NAME.llbc" -eval-drops
  run_one "${ART_NAME}__strict_joins" "$ART/$ART_NAME.llbc" -strict-joins
  run_one "${ART_NAME}__splitfilter" "$ART/$ART_NAME.llbc" -split-files -filter-trait-methods
done
echo "MATRIX_DONE" >> "$SUM"
