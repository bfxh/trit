#!/usr/bin/env bash
set +e
TC=/mnt/e/tmp/trit-parity-tools-20261222/rustup/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu
export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup
export CARGO_HOME=/mnt/e/tmp/trit-parity-tools-20261222/cargo
export PATH="$CARGO_HOME/bin:$TC/bin:/usr/local/bin:/usr/bin:/bin"
export RUSTUP_TOOLCHAIN=nightly-2026-11-25-x86_64-unknown-linux-gnu
export MIRI_SYSROOT=/tmp/trit-parity-tools-20261222/miri-sysroot-r27
export CARGO_NET_OFFLINE=true
export CARGO_BUILD_JOBS=2
EV=/mnt/e/tmp/trit-parity-tools-20261222/r29-evidence
cd /mnt/e/tmp/trit-parity-tools-20261222/r29-evidence/r29-miri-ws

CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/r29-native-target RUSTFLAGS="" R29_NATIVE_FULL=1 cargo run --release --offline --bin assign_pos > "$EV/miri-assign-native.log" 2>&1
RCN=$?
echo "MIRI_ASSIGN_NATIVE_EXIT=$RCN" >> "$EV/miri-assign-native.log"
echo "NATIVE_EXIT=$RCN"

CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/r29-miri-sb-target MIRIFLAGS="" timeout 900 cargo miri run --release --offline --bin assign_pos > "$EV/miri-assign-sb.log" 2>&1
RCS=$?
echo "MIRI_ASSIGN_SB_EXIT=$RCS" >> "$EV/miri-assign-sb.log"
echo "SB_EXIT=$RCS"

CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/r29-miri-tb-target MIRIFLAGS="-Zmiri-tree-borrows" timeout 900 cargo miri run --release --offline --bin assign_pos > "$EV/miri-assign-tb.log" 2>&1
RCT=$?
echo "MIRI_ASSIGN_TB_EXIT=$RCT" >> "$EV/miri-assign-tb.log"
echo "TB_EXIT=$RCT"

echo "ALL_R29_MIRI_RUNS_DONE"
exit 0
