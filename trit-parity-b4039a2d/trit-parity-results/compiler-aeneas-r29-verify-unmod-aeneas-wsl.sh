#!/usr/bin/env bash
set +e
AENEAS=/tmp/trit-parity-tools-20261222/aeneas-build/aeneas/src/_build/default/main.exe
EV=/mnt/e/tmp/trit-parity-tools-20261222/r29-evidence
OUTLOG=$EV/r29-fresh-unmod-aeneas-verify.log
: > "$OUTLOG"
echo "AENEAS_VERSION=$($AENEAS -version 2>&1)" >> "$OUTLOG"

for JOB in count_unmod:UnmodCountAeneas:count lenget_unmod:UnmodReadersAeneas:readers andor_unmod:AndOrRepro:andor; do
  IFS=: read TAG SUB KEY <<< "$JOB"
  D=/tmp/r29-fresh-aeneas-$KEY
  rm -rf "$D" && mkdir -p "$D"
  cp "$EV/batch/llbc-$TAG.llbc" "$D/trit_core.llbc"
  (cd "$D" && "$AENEAS" -backend lean -no-progress-bar -split-files -filter-trait-methods -subdir "$SUB" trit_core.llbc) > "$D/stdout-stderr.log" 2>&1
  RC=$?
  echo "JOB=$TAG SUB=$SUB AENEAS_EXIT=$RC" >> "$OUTLOG"
  cp "$D/stdout-stderr.log" "$EV/r29-fresh-aeneas-$KEY.log"
  if [ -d "$D/$SUB" ]; then
    for f in Types.lean Funs.lean; do
      if [ -f "$D/$SUB/$f" ]; then
        sha256sum "$D/$SUB/$f" >> "$OUTLOG"
      fi
    done
  fi
done
echo "WSL_SCRIPT_DONE" >> "$OUTLOG"
