#!/usr/bin/env bash
set -uo pipefail
TC=/mnt/e/tmp/trit-parity-tools-20261222/rustup/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu
export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup
export CARGO_HOME=/home/lbx13/.cargo
export LD_LIBRARY_PATH="$TC/lib"
export RUSTC=$TC/bin/rustc
export PATH=$TC/bin:/home/lbx13/.cargo/bin:/mnt/e/tmp/trit-parity-tools-20261222/cargo/bin:/usr/local/bin:/usr/bin:/bin
export RUSTUP_TOOLCHAIN=nightly-2026-11-25-x86_64-unknown-linux-gnu
export CARGO_TARGET_DIR=/tmp/r32-d-extract/target
export CARGO_NET_OFFLINE=true
export CARGO_BUILD_JOBS=4

CHARON=/tmp/trit-parity-tools-20261222/target-charon/release/charon
AENEAS_MAIN=/tmp/trit-parity-tools-20261222/aeneas-build/aeneas/src/_build/default/main.exe
AENEAS_BIN=/tmp/trit-parity-tools-20261222/aeneas-build/aeneas/bin-aeneas

REPO_WS=/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation
BASE=/tmp/r32-d-extract
OUT=/mnt/f/r32-work-20261226/logs/wsl-charon
mkdir -p "$OUT"
if [ -e "$BASE" ]; then
  echo "BASE_ALREADY_EXISTS_ABORT" >&2
  exit 2
fi
mkdir -p "$BASE/ws" "$OUT/artifacts"

tar -C "$REPO_WS" --exclude=./target -cf - . | tar -C "$BASE/ws" -xf -
WS="$BASE/ws"
ws_hash() {
  (cd "$WS" && find . -type f ! -path "./target/*" -exec sha256sum {} + | LC_ALL=C sort -k2 | sha256sum | cut -d' ' -f1)
}

SUM="$OUT/r32-charon-extract-summary.log"
: > "$SUM"
BULK_REPO=$(sha256sum "$REPO_WS/crates/trit-core/src/bulk.rs" | cut -d' ' -f1)
BULK_COPY=$(sha256sum "$WS/crates/trit-core/src/bulk.rs" | cut -d' ' -f1)
WS_HASH_BEFORE=$(ws_hash)
{
  echo "BULK_REPO_SHA256=$BULK_REPO"
  echo "BULK_COPY_SHA256=$BULK_COPY"
  echo "WS_HASH_BEFORE=$WS_HASH_BEFORE"
  echo "CHARON_VERSION=$("$CHARON" version 2>&1)"
  echo "CHARON_TOOLCHAIN=$("$CHARON" toolchain-version 2>&1)"
  echo "AENEAS_MAIN_VERSION=$("$AENEAS_MAIN" -version 2>&1)"
  echo "AENEAS_BIN_VERSION=$("$AENEAS_BIN" -version 2>&1)"
} >> "$SUM"

"$AENEAS_MAIN" -help > "$OUT/aeneas-main-help.txt" 2>&1
"$AENEAS_BIN" -help > "$OUT/aeneas-bin-help.txt" 2>&1
"$CHARON" cargo --help > "$OUT/charon-cargo-help.txt" 2>&1

run_charon_job() {
  TAG=$1
  shift
  ODIR="$BASE/job-$TAG"
  mkdir -p "$ODIR"
  STARTS=(--start-from 'trit_core::bulk::TriVec::and_assign' --start-from 'trit_core::bulk::TriVec::or_assign')
  (cd "$WS" && "$CHARON" cargo "$@" --dest-file "$ODIR/trit_core.llbc" "${STARTS[@]}" -- -p trit-core --lib) > "$OUT/charon-$TAG.log" 2>&1
  RC=$?
  echo "CHARON_JOB=$TAG EXIT=$RC" >> "$SUM"
  if [ -f "$ODIR/trit_core.llbc" ]; then
    sha256sum "$ODIR/trit_core.llbc" >> "$SUM"
    cp "$ODIR/trit_core.llbc" "$OUT/artifacts/$TAG.llbc"
  fi
}

run_charon_job llbc_preset_aeneas --preset=aeneas
run_charon_job ullbc_preset_aeneas --preset=aeneas --ullbc
run_charon_job llbc_mir_built --preset=aeneas --mir built
run_charon_job llbc_mir_promoted --preset=aeneas --mir promoted
run_charon_job llbc_old_defaults --preset=old-defaults
run_charon_job llbc_raw_mir --preset=raw-mir

WS_HASH_AFTER=$(ws_hash)
BULK_COPY_AFTER=$(sha256sum "$WS/crates/trit-core/src/bulk.rs" | cut -d' ' -f1)
echo "WS_HASH_AFTER=$WS_HASH_AFTER" >> "$SUM"
echo "BULK_COPY_AFTER_SHA256=$BULK_COPY_AFTER" >> "$SUM"
if [ "$WS_HASH_BEFORE" = "$WS_HASH_AFTER" ] && [ "$BULK_REPO" = "$BULK_COPY_AFTER" ]; then
  echo "UNMODIFIED_SOURCE_VERIFIED_UNCHANGED=YES" >> "$SUM"
else
  echo "UNMODIFIED_SOURCE_VERIFIED_UNCHANGED=NO" >> "$SUM"
fi
echo "SCRIPT_DONE" >> "$SUM"
