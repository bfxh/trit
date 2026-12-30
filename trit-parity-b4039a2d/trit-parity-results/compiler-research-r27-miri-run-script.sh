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

# 1. Official Miri Stacked Borrows (default flags) positive differential
L1="$EV/miri-official-sb-pos.log"
CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/target-miri-sb MIRIFLAGS="" \
  timeout 900 cargo miri run --release --offline --bin miri_pos > "$L1" 2>&1
RC1=$?
echo "MIRI_SB_POS_EXIT=$RC1" >> "$L1"
echo "MIRI_SB_POS_EXIT=$RC1"
grep -E "MIRI_POS|error|Undefined Behavior" "$L1" | tail -10

# 2. Official Miri Tree Borrows (-Zmiri-tree-borrows) positive differential
L2="$EV/miri-official-tb-pos.log"
CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/target-miri-tb MIRIFLAGS="-Zmiri-tree-borrows" \
  timeout 900 cargo miri run --release --offline --bin miri_pos > "$L2" 2>&1
RC2=$?
echo "MIRI_TB_POS_EXIT=$RC2" >> "$L2"
echo "MIRI_TB_POS_EXIT=$RC2"
grep -E "MIRI_POS|error|Undefined Behavior" "$L2" | tail -10

# 3. Official Miri SB negative OOB UB test (expected non-zero exit)
L3="$EV/miri-official-sb-oob-neg.log"
CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/target-miri-sb MIRIFLAGS="" \
  timeout 300 cargo miri run --release --offline --bin miri_oob_neg > "$L3" 2>&1
RC3=$?
echo "MIRI_SB_OOB_RAW_EXIT=$RC3" >> "$L3"
echo "MIRI_SB_OOB_RAW_EXIT=$RC3 (non-zero expected)"
grep -iE "undefined behavior|out-of-bounds|UNREACHABLE_IF_UB" "$L3" | head -20

# 4. Official Miri TB negative OOB UB test (expected non-zero exit)
L4="$EV/miri-official-tb-oob-neg.log"
CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/target-miri-tb MIRIFLAGS="-Zmiri-tree-borrows" \
  timeout 300 cargo miri run --release --offline --bin miri_oob_neg > "$L4" 2>&1
RC4=$?
echo "MIRI_TB_OOB_RAW_EXIT=$RC4" >> "$L4"
echo "MIRI_TB_OOB_RAW_EXIT=$RC4 (non-zero expected)"
grep -iE "undefined behavior|out-of-bounds|UNREACHABLE_IF_UB" "$L4" | head -20

echo "ALL_OFFICIAL_MIRI_RUNS_SCRIPT_DONE"
exit 0
