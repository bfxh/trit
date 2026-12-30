#!/usr/bin/env bash
set +e
TC=/mnt/e/tmp/trit-parity-tools-20261222/rustup/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu
export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup
export CARGO_HOME=/mnt/e/tmp/trit-parity-tools-20261222/cargo
export PATH="$CARGO_HOME/bin:$TC/bin:/usr/local/bin:/usr/bin:/bin"
export RUSTUP_TOOLCHAIN=nightly-2026-11-25-x86_64-unknown-linux-gnu
export CARGO_NET_OFFLINE=false
export CARGO_BUILD_JOBS=2
export CARGO_TARGET_DIR=/tmp/trit-parity-tools-20261222/target-r27-miri-setup
export MIRI_SYSROOT=/tmp/trit-parity-tools-20261222/miri-sysroot-r27

LOG=/mnt/e/tmp/trit-parity-tools-20261222/r27-evidence/miri-setup-online.log
cd /mnt/e/tmp/trit-parity-tools-20261222/r27-evidence/r27-miri-ws
{
  echo "=== ONLINE cargo miri setup (authorized by user for official Miri setup/run) ==="
  echo "MIRI_SYSROOT=$MIRI_SYSROOT"
  date -u
  timeout 900 cargo miri setup
  RC_SETUP=$?
  echo "CARGO_MIRI_SETUP_ONLINE_EXIT=$RC_SETUP"
  date -u
  ls -la "$MIRI_SYSROOT" 2>/dev/null
  find "$MIRI_SYSROOT" -maxdepth 4 -name "libstd*" -o -name "libcore*" 2>/dev/null | head -20
} > "$LOG" 2>&1
tail -n 30 "$LOG"
exit 0
