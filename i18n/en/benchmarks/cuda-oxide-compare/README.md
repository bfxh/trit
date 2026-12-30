# NVIDIA cuda-oxide comparison (f32 matrix multiply)

Same card, same shape, same layout, same timing methodology, pitting **NVIDIA cuda-rust (cuda-oxide, Rust → PTX)**
against this repo's `crates/trit-gpu` WGSL kernel.

- Shape: `C[m][n] = Σ_k A[m][k]·Bᵀ[n][k]`, `m=512, k=4096, n=512` (B stored transposed)
- Timing: warmup 10; 5 groups × 20 runs, median; readings uniformly **ps/MAC**

## Measurements (RTX 4060 Ti, driver 616.92, WSL2 Ubuntu 24.04, sm_89; paired rerun 2026-10-25)

| Kernel | cuda-oxide | This repo's WGSL (latest) | Faster |
|---|---|---|---|
| naive (2D 16×16 block) | 6.205 | **3.141** | this repo **2.0×** |
| tiled 16×16 | 2.225 | **0.829** | this repo **2.7×** |
| reg2×2 + K8 | 1.348 | **0.759** | this repo **1.8×** |
| reg4×4 + K8 | 1.557 | **0.393** | this repo **4.0×** |
| **best vs best** | 1.348 (reg2) | **0.301** (reg4 + K32) | this repo **4.5×** |

(2026-10-25 `2c4e77d` rerun; ternary best `main_splitk` 0.1002 ps/MAC, see `crates/trit-gpu/README.md`.)

**Two root causes**: neither thread mapping nor FMA contraction, but **two memory-layer accounts**.

1. **Access width**: cuda-oxide reference kernels all use scalar `f32` (global 32-bit, shared reads also 32-bit).
   This repo switches to 128-bit—global `array<vec4<f32>>` readonly view (same buffer), shared memory organized as
   `vec4<f32>`, one inner read feeds 4 multiply-adds.
2. **Shared memory bank conflicts**: row stride 8 vec4 = 128 B, equal to the width of all 32 banks,
   so 16 rows in the same warp all land on the same set of banks. First try "+1 vec4 row padding", then change to
   `part ^ (row >> k)` XOR swizzle.

| Kernel | Original | 128-bit load | + swizzle | Final |
|---|---|---|---|---|
| naive 2D | 6.24 | **3.12** | — | **3.12** |
| tiled 16×16 | 2.37 | 1.77 | 0.84 | **0.84** |
| reg2 + K8 | 1.45 | 1.16 | 0.76 | **0.76** |
| reg4 + K8 | 1.34 | 1.00 | 0.40 | **0.40** |
| reg4 + K32 | — | 0.91 | 0.30 | **0.298** |

**Methodology note (not dodging)**: the four pairs are still the same algorithm and same thread/block structure, but vectorized loads are an **implementation-level** difference—
NVIDIA's reference kernels did not do this. If they also used 128-bit loads, the gap would shrink (magnitude unknown). This is
a "same-structure implementation race", not an "algorithmic generation gap". On the ternary side (this repo's own backend), we also tried changing shared reads to `vec4<u32>`,
which was slower instead (o3 0.110 → 0.126): ternary per-MAC is already popc-dominated, so cutting shared reads gives no return.

**Also**: this repo's ternary kernel `main_splitk` at 0.101 ps/MAC vs cuda-oxide's best f32 0.298 is about **3×**
(vs its best 1.348 about 13×). Ternary/binary are different representations and tasks, not a same-scale conclusion.

## Environment (local machine, verified runnable 2026-10-25)

cuda-oxide only supports Linux (CUDA 13 + LLVM 21 + Rust pinned to 1.99.1). Windows host uses WSL2:

1. WSL2 Ubuntu 24.04 (GPU passthrough already works: `wsl -e nvidia-smi -L` sees the card)
2. CUDA Toolkit 13.0 (WSL repo):
   ```bash
   wget https://developer.download.nvidia.com/compute/cuda/repos/wsl-ubuntu/x86_64/cuda-keyring_1.1-1_all.deb
   sudo dpkg -i cuda-keyring_1.1-1_all.deb && sudo apt update && sudo apt install -y cuda-toolkit-13-0
   ```
3. LLVM 21 + clang 21: `llvm.sh 21` + `libclang-21-dev libclang-cpp21-dev libclang-common-21-dev`
4. Rust: `rustup toolchain install 1.99.1` + `rust-src rustc-dev llvm-tools`
   (`static.rust-lang.org` often times out in WSL; use `RUSTUP_DIST_SERVER=https://rsproxy.cn`)
5. Clone <https://github.com/NVIDIA/cuda-rust> (if WSL can't reach GitHub, clone on the host and copy in),
   `cd cuda-oxide && cargo +1.99.1 install --path crates/cargo-oxide --locked`,
   then `cargo oxide setup` (build codegen backend), `cargo oxide doctor` (should be all green)
6. This directory: replace `__CUDA_RUST__` in `Cargo.toml` with the local checkout path,
   ```bash
   export PATH=/usr/local/cuda/bin:$PATH
   cargo oxide run --arch sm_89
   ```

## Not done

- Only tested one card, one size tier; no cutile-rs (Tile model) comparison.
- Did not add vectorized loads or bank swizzle to the cuda-oxide reference kernels (a large part of this repo's lead comes from there, see methodology note above).
- Did not test mixed precision or block-shape search (the BLOCK 16/32/64 trade-off only got a coarse regression scan, not a full one).
- Ternary-side "3-popc + split-K" **is done** (`main_splitk`, 0.1002 ps/MAC; POPC utilization 88%,
  theoretical headroom about 1.1×). New ternary kernels are still constrained by the `matmul.rs` 792/800 line budget.