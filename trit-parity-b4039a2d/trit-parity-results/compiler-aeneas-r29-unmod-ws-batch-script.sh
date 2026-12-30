#!/usr/bin/env bash
set +e
TC=/mnt/e/tmp/trit-parity-tools-20261222/rustup/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu
export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup
export CARGO_HOME=/home/lbx13/.cargo
export LD_LIBRARY_PATH="$TC/lib"
export RUSTC=$TC/bin/rustc
export PATH=$TC/bin:/home/lbx13/.cargo/bin:/mnt/e/tmp/trit-parity-tools-20261222/cargo/bin:/usr/local/bin:/usr/bin:/bin
export RUSTUP_TOOLCHAIN=nightly-2026-11-25-x86_64-unknown-linux-gnu
export CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/r29-target-charon-tritsep
export CARGO_NET_OFFLINE=true
export CARGO_BUILD_JOBS=4

CHARON=/tmp/trit-parity-tools-20261222/target-charon/release/charon
AENEAS=/tmp/trit-parity-tools-20261222/aeneas-build/aeneas/src/_build/default/main.exe
WS=/mnt/c/Users/lbx13/Doubao/chats/2026-12-17/new-chat-1/trit-parity-b4039a2d/trit-separation
EV=/mnt/e/tmp/trit-parity-tools-20261222/r29-evidence/batch
mkdir -p "$EV"

WS_HASH_BEFORE=$(cd "$WS" && find . -type f ! -path "*/target/*" -exec sha256sum {} + | LC_ALL=C sort -k2 | sha256sum | cut -d' ' -f1)
echo "WS_HASH_BEFORE=$WS_HASH_BEFORE" | tee "$EV/batch-summary.log"
echo "CHARON_VERSION=$("$CHARON" version 2>&1)" | tee -a "$EV/batch-summary.log"
echo "CHARON_TOOLCHAIN=$("$CHARON" toolchain-version 2>&1)" | tee -a "$EV/batch-summary.log"
echo "AENEAS_VERSION=$("$AENEAS" -version 2>&1)" | tee -a "$EV/batch-summary.log"

run_job() {
  TAG=$1
  shift
  STARTS=()
  for s in "$@"; do STARTS+=(--start-from "$s"); done
  ODIR=/tmp/trit-parity-tools-20261222/r29-batch-llbc-$TAG
  mkdir -p "$ODIR" && rm -f "$ODIR"/*
  (cd "$WS" && "$CHARON" cargo --preset=aeneas --dest-file "$ODIR/trit_core.llbc" "${STARTS[@]}" -- -p trit-core --lib) > "$EV/charon-$TAG.log" 2>&1
  CRC=$?
  echo "JOB=$TAG CHARON_EXIT=$CRC" | tee -a "$EV/batch-summary.log"
  if [ -f "$ODIR/trit_core.llbc" ]; then
    sha256sum "$ODIR/trit_core.llbc" >> "$EV/batch-summary.log"
    cp "$ODIR/trit_core.llbc" "$EV/llbc-$TAG.llbc"
    for MODE in single splitfilter; do
      AODIR=/tmp/trit-parity-tools-20261222/r29-batch-aeneas-$TAG-$MODE
      mkdir -p "$AODIR" && rm -rf "$AODIR"/*
      cp "$ODIR/trit_core.llbc" "$AODIR/"
      if [ "$MODE" = "single" ]; then
        (cd "$AODIR" && "$AENEAS" -backend lean -no-progress-bar trit_core.llbc) > "$EV/aeneas-$TAG-$MODE.log" 2>&1
      else
        (cd "$AODIR" && "$AENEAS" -backend lean -no-progress-bar -split-files -filter-trait-methods trit_core.llbc) > "$EV/aeneas-$TAG-$MODE.log" 2>&1
      fi
      ARC=$?
      echo "JOB=$TAG MODE=$MODE AENEAS_EXIT=$ARC" | tee -a "$EV/batch-summary.log"
      ADEST="$EV/aeneas-$TAG-$MODE"
      mkdir -p "$ADEST" && rm -rf "$ADEST"/*
      cp "$AODIR"/*.lean "$ADEST/" 2>/dev/null || true
    done
  fi
}

run_job andor_unmod 'trit_core::bulk::TriVec::and_assign' 'trit_core::bulk::TriVec::or_assign'
run_job count_unmod 'trit_core::bulk::TriVec::count_unknowns'
run_job lenget_unmod 'trit_core::bulk::TriVec::len' 'trit_core::bulk::TriVec::try_get' 'trit_core::bulk::TriVec::is_empty' 'trit_core::bulk::TriVec::words'

WS_HASH_AFTER=$(cd "$WS" && find . -type f ! -path "*/target/*" -exec sha256sum {} + | LC_ALL=C sort -k2 | sha256sum | cut -d' ' -f1)
echo "WS_HASH_AFTER=$WS_HASH_AFTER" | tee -a "$EV/batch-summary.log"
if [ "$WS_HASH_BEFORE" = "$WS_HASH_AFTER" ]; then
  echo "UNMODIFIED_SOURCE_WORKSPACE_VERIFIED_UNCHANGED=YES" | tee -a "$EV/batch-summary.log"
else
  echo "UNMODIFIED_SOURCE_WORKSPACE_VERIFIED_UNCHANGED=NO" | tee -a "$EV/batch-summary.log"
fi
