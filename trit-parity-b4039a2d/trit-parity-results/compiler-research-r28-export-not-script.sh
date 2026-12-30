#!/usr/bin/env bash
set -e
TC=/mnt/e/tmp/trit-parity-tools-20261222/rustup/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu
export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup
export CARGO_HOME=/mnt/e/tmp/trit-parity-tools-20261222/cargo
export PATH="$CARGO_HOME/bin:$TC/bin:/usr/local/bin:/usr/bin:/bin"
export RUSTUP_TOOLCHAIN=nightly-2026-11-25-x86_64-unknown-linux-gnu
export CARGO_NET_OFFLINE=true
export CARGO_BUILD_JOBS=2

EV=/mnt/e/tmp/trit-parity-tools-20261222/r28-evidence
cd /mnt/e/tmp/trit-parity-tools-20261222/native-diff-ws
CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/target-r28-inline-not \
  cargo rustc --release --offline -p trit-core-orig --lib -- -Z inline-mir=yes -Z inline-mir-threshold=1000 -Z inline-mir-hint-threshold=1000 --emit=mir > "$EV/not-inline-cargo.log" 2>&1
echo "NOT_CARGO_EXIT=$?" >> "$EV/not-inline-cargo.log"
F=$(find /tmp/trit-parity-tools-20261222/target-r28-inline-not -name "*.mir" | head -1)
cp "$F" "$EV/orig_not_inline_full.mir"
sha256sum "$F"
echo "NOT_MIR_COPIED"
