#!/usr/bin/env bash
# 后端单包快车道：只编译/检查 trit-build，不跑全工作区。
# 用法：bash scripts/trit-build-fast.sh
set -euo pipefail

cd "$(dirname "$0")/.." || exit 1

cargo fmt -p trit-build --check
cargo clippy -p trit-build --all-targets --locked -- -D warnings
cargo nextest run -p trit-build --locked
