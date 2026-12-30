#!/usr/bin/env bash
set +e
TC=/mnt/e/tmp/trit-parity-tools-20261222/rustup/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu
export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup
export CARGO_HOME=/mnt/e/tmp/trit-parity-tools-20261222/cargo
export PATH="$CARGO_HOME/bin:$TC/bin:/usr/local/bin:/usr/bin:/bin"
LOG=/mnt/e/tmp/trit-parity-tools-20261222/r27-evidence/miri-install.log
{
  echo "=== date / env check ==="
  date -u
  echo "RUSTUP_HOME=$RUSTUP_HOME"
  echo "CARGO_HOME=$CARGO_HOME"
  echo "RUSTUP_BIN=$(command -v rustup)"
  ls -la "$(command -v rustup)"
  rustup --version
  echo "=== rustup toolchain list ==="
  rustup toolchain list
  echo "=== components BEFORE install ==="
  rustup component list --installed --toolchain nightly-2026-11-25-x86_64-unknown-linux-gnu
  echo "BEFORE_LIST_EXIT=$?"
  echo "=== rustup component add miri (authorized by user, online) ==="
  timeout 600 rustup component add miri --toolchain nightly-2026-11-25-x86_64-unknown-linux-gnu
  RC_ADD=$?
  echo "MIRI_COMPONENT_ADD_EXIT=$RC_ADD"
  echo "=== components AFTER install ==="
  rustup component list --installed --toolchain nightly-2026-11-25-x86_64-unknown-linux-gnu
  echo "AFTER_LIST_EXIT=$?"
  ls -la "$TC/bin"
  if [ -x "$TC/bin/miri" ]; then
    "$TC/bin/miri" --version
    echo "MIRI_VERSION_EXIT=$?"
  fi
  if [ -x "$TC/bin/cargo-miri" ]; then
    "$TC/bin/cargo-miri" --version
    echo "CARGO_MIRI_VERSION_EXIT=$?"
  fi
  echo "MIH_INSTALL_SCRIPT_DONE"
} > "$LOG" 2>&1
cat "$LOG"
exit 0
