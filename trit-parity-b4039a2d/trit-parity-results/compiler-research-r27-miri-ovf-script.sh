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
EV=/mnt/e/tmp/trit-parity-tools-20261222/r27-evidence
cd /mnt/e/tmp/trit-parity-tools-20261222/r27-evidence/r27-miri-ws

L1="$EV/miri-overflow-arith-sb.log"
CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/target-miri-sb MIRIFLAGS="" \
  timeout 300 cargo miri run --release --offline --bin miri_ovf > "$L1" 2>&1
RC1=$?
echo "MIRI_OVF_SB_EXIT=$RC1" >> "$L1"

L2="$EV/miri-overflow-arith-tb.log"
CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/target-miri-tb MIRIFLAGS="-Zmiri-tree-borrows" \
  timeout 300 cargo miri run --release --offline --bin miri_ovf > "$L2" 2>&1
RC2=$?
echo "MIRI_OVF_TB_EXIT=$RC2" >> "$L2"

echo "MIRI_OVF_SB_EXIT=$RC1 MIRI_OVF_TB_EXIT=$RC2"
grep -E "MIRI_OVERFLOW_ARITH_PASS|error" "$L1" "$L2"
exit 0
