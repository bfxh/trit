# AArch64 NEON reference verification (real CI machine)

Status: local x86-64 only does cross-compile check; GitHub Actions `ubuntu-24.04-arm` has run real-machine correctness and NEON benchmarks.

## Scope

- `GF(3) add/mul`: NEON `vqtbl1q_u8` 16-entry lookup table, against scalar LUT.
- Input/output are bytes `0/1/2`; `add` indexes `a+b`, `mul` indexes `3a+b`.
- Code: [src/main.rs](src/main.rs).

## CI measurements (2026-11-08, ubuntu-24.04-arm)

- `arch=aarch64 os=linux`
- Correctness: 20 lengths + 9 truth pairs all pass
- GF(3) add: scalar 1.075 ns/B, NEON 0.047 ns/B, **23.03×**
- GF(3) mul: scalar 1.073 ns/B, NEON 0.047 ns/B, **23.02×**

> CI runner model/frequency not recorded; this is a single CI reading, no cross-machine promise.

## Check command

```bash
cd other-languages/asm-arm64
cargo check --target aarch64-unknown-linux-gnu
```

Running `cargo check` directly on an x86-64 host triggers `compile_error!`, intentionally: this crate is AArch64-only.

## Run

The CI `conformance` workflow's `arm64-neon` job runs on `ubuntu-24.04-arm`:

```bash
cd other-languages/asm-arm64
cargo run --release
```

Local x86-64 can only cross-compile check, not run.

## SVE

SVE not implemented yet:

- No SVE hardware on this machine, and no usable SVE emulator;
- Stable Rust 1.99's SVE intrinsics are still the `stdarch_aarch64_sve` unstable feature (rust-lang/rust#145052).

Run NEON on ARM64 hardware first; SVE waits until stable toolchain and hardware are available.

## Evidence levels

- **Compile check**: local `cargo check --target aarch64-unknown-linux-gnu` passes.
- **CI real machine**: `cargo run --release` passes on `ubuntu-24.04-arm`, readings above.
- **SVE**: not verified on real hardware, no performance claims.