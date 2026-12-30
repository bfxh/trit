#!/usr/bin/env bash
set -uo pipefail
TC=/mnt/e/tmp/trit-parity-tools-20261222/rustup/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu
export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup
export CARGO_HOME=/home/lbx13/.cargo
export LD_LIBRARY_PATH="$TC/lib"
export RUSTC=$TC/bin/rustc
export PATH=$TC/bin:/home/lbx13/.cargo/bin:/mnt/e/tmp/trit-parity-tools-20261222/cargo/bin:/usr/local/bin:/usr/bin:/bin
export RUSTUP_TOOLCHAIN=nightly-2026-11-25-x86_64-unknown-linux-gnu
export CARGO_TARGET_DIR=/tmp/r32-d-extract/target-nodedup
export CARGO_NET_OFFLINE=true
export CARGO_BUILD_JOBS=4
CHARON=/tmp/trit-parity-tools-20261222/target-charon/release/charon
AENEAS=/tmp/trit-parity-tools-20261222/aeneas-build/aeneas/src/_build/default/main.exe
WS=/tmp/r32-d-extract/ws
OUT=/mnt/f/r32-work-20261226/logs/wsl-charon-nodedup
mkdir -p "$OUT"
ODIR=/tmp/r32-d-extract/job-nodedup
if [ -e "$ODIR" ]; then echo "ODIR_EXISTS_ABORT"; exit 2; fi
mkdir -p "$ODIR"
(cd "$WS" && "$CHARON" cargo --preset=aeneas --no-dedup-serialized-ast --dest-file "$ODIR/trit_core.llbc" \
  --start-from 'trit_core::bulk::TriVec::and_assign' --start-from 'trit_core::bulk::TriVec::or_assign' -- -p trit-core --lib) > "$OUT/charon-nodedup.log" 2>&1
CRC=$?
echo "CHARON_NODEDUP_EXIT=$CRC" >> "$OUT/summary.log"
if [ -f "$ODIR/trit_core.llbc" ]; then
  sha256sum "$ODIR/trit_core.llbc" | tee -a "$OUT/summary.log"
  cp "$ODIR/trit_core.llbc" "$OUT/trit_core_nodedup.llbc"
  ADIR=/tmp/r32-d-extract/aeneas-nodedup
  if [ -e "$ADIR" ]; then echo "ADIR_EXISTS_ABORT"; exit 3; fi
  mkdir -p "$ADIR"
  cp "$ODIR/trit_core.llbc" "$ADIR/trit_core.llbc"
  (cd "$ADIR" && "$AENEAS" -backend lean -no-progress-bar trit_core.llbc) > "$OUT/aeneas-nodedup.log" 2>&1
  echo "AENEAS_NODEDUP_EXIT=$?" >> "$OUT/summary.log"
  cp "$ADIR"/*.lean "$OUT/" 2>/dev/null || true
fi
WS_HASH=$(cd "$WS" && find . -type f ! -path "./target/*" -exec sha256sum {} + | LC_ALL=C sort -k2 | sha256sum | cut -d' ' -f1)
echo "WS_HASH_AFTER_NODEDUP=$WS_HASH" >> "$OUT/summary.log"
echo "DONE" >> "$OUT/summary.log"
