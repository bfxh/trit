#!/usr/bin/env bash
# Extract real ULLBC of std/alloc allocator and OOM chain from local rust-src full-MIR sysroot.
set -euo pipefail
export RUSTUP_HOME=/mnt/e/tmp/trit-parity-tools-20261222/rustup
export RUSTUP_TOOLCHAIN=nightly-2026-11-25
export CARGO_NET_OFFLINE=true
export RUSTC="$RUSTUP_HOME/toolchains/nightly-2026-11-25-x86_64-unknown-linux-gnu/bin/rustc"
CH=/tmp/trit-parity-tools-20261222/target-charon/release/charon
mkdir -p /tmp/r30-std-llbc
cd /tmp/r30-std-ws
$CH cargo \
  --sysroot /home/lbx13/.cache/charon/miri-sysroot/nightly-2026-11-25 \
  --ullbc \
  --mir elaborated \
  --no-dedup-serialized-ast \
  --dest-file /tmp/r30-std-llbc/std_alloc_chain_v3_nodedup.llbc \
  --start-from "alloc::alloc::alloc" \
  --start-from "alloc::alloc::dealloc" \
  --start-from "alloc::alloc::handle_alloc_error" \
  --start-from "std::alloc::__default_lib_allocator::__rdl_alloc" \
  --start-from "std::alloc::__default_lib_allocator::__rdl_dealloc" \
  --start-from "std::alloc::rust_oom" \
  --start-from "std::process::abort" \
  --include "alloc::alloc::alloc" \
  --include "alloc::alloc::dealloc" \
  --include "alloc::alloc::dealloc_nonnull" \
  --include "alloc::alloc::handle_alloc_error" \
  --include "alloc::alloc::rt_error" \
  --include "std::alloc::__default_lib_allocator" \
  --include "std::alloc::rust_oom" \
  --include "std::sys::alloc" \
  --include "std::process::abort" \
  --include "std::sys::pal::unix::abort_internal" \
  --include "std::sys::backtrace::__rust_end_short_backtrace" \
  --include "core::alloc::layout" \
  --include "core::ptr::non_null::NonNull::new_unchecked" \
  --include "core::hint::black_box" \
  --include "core::ptr::null_mut" \
  --include "core::mem::size_of" \
  --include "core::cmp::Ord::max" \
  --include "core::cmp::max" \
  -- --offline -j 2
cp /tmp/r30-std-llbc/std_alloc_chain_v3_nodedup.llbc /mnt/f/r30-work-20261225/work/r30-std-llbc/std_alloc_chain_v3_nodedup.llbc
sha256sum /mnt/f/r30-work-20261225/work/r30-std-llbc/std_alloc_chain_v3_nodedup.llbc
