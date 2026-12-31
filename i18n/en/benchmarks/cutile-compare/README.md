# NVIDIA cuTile (cutile-rs) comparison (f32 matrix multiply)

On the same card (RTX 4060 Ti), same shape (512×4096×512), and same timing methodology (warmup 5; median of 5 groups × 20 runs;
readings normalized to **ps/MAC**), compare NVIDIA's **cuTile (Tile model, Rust → CUDA Tile IR)** with this repository's
`crates/trit-gpu` WGSL kernel.

## Tuned readings (2026-10-25)

| Implementation | Configuration | ps/MAC |
|---|---|---|
| cuTile `gemm` (**tile search optimum**) | 32×256×8 | **0.492** |
| cuTile `gemm` (official example default) | 16×16×8 | 2.711 |
| cuTile `gemm` + split-K×2/×4/×8 | 32×256×8 | 0.693 / 0.684 / 0.727 (**negative gain**) |
| This repo f32 `main_tiled4k32` | 4×4 + K32 | **0.301** |
| This repo f32 `main_tiled2k8_f16` (fp16 storage) | 2×2 + K8 | 0.635 |
| cuda-oxide best (reg2-K8) | 2×2 + K8 | 1.348 |

**Conclusion**: after completing the tile search, cuTile drops from 2.71 to **0.492** (5.5×); this repo's best f32 remains 0.301,
meaning this repo is about **1.63×** faster (the earlier default-tile calculation of 8.7× no longer holds).

## Tile search (all measured)

| BM×BN×BK | ps/MAC | | BM×BN×BK | ps/MAC |
|---|---|---|---|---|
| 16×16×8 | 2.711 | | 64×64×4 | 1.279 |
| 16×16×16 | 4.128 | | 64×64×8 | 1.076 |
| 32×32×8 | 2.184 | | 128×64×8 | 1.120 |
| 32×32×16 | 2.045 | | 64×128×8 | 1.031 |
| 64×32×16 | 1.178 | | 128×128×8 | 2.523 |
| 32×64×16 | 1.155 | | 128×128×16 | 3.392 |
| 64×64×8 | 1.152 | | 128×64×16 | 1.598 |
| 64×64×16 | 2.842 | | 64×128×16 | 1.370 |
| 64×64×32 | 2.134 | | 32×128×8 | 0.833 |
| 128×32×8 | 1.156 | | 64×128×4 | 0.725 |
| 64×256×8 | 1.958 | | **32×256×8** | **0.492** |
| 32×256×4 | 0.615 | | 16×256×8 | 0.519 |
| 32×512×8 | 1.275 | | 16×512×8 | 1.077 |
| 64×256×4 | 2.491 | | | |

Pattern: large `BN` with small `BM` (32×256) is clearly better; `BK=8` is consistently better than 16/32/4;
128×128 instead regresses (register/shared-memory pressure).

## split-K (negative result)

Two-stage implementation: `gemm_split` writes `[S*m, n]` in K segments, and `reduce_splits` sums the S segments (32×256×8).

| S | ps/MAC |
|---|---|
| 1 (equivalent single segment) | 0.664 |
| 2 | 0.693 |
| 4 | 0.684 |
| 8 | 0.727 |

S=1 is actually the fastest ⇒ for this shape (32 tiles, 22 SMs), parallelism is already sufficient, and split-K only adds reduce and memory-access overhead.
Note that S=1's 0.664 is slower than the single-kernel 0.492, showing that the two-stage approach itself has fixed overhead.

## The 32×256 jump: proven / unproven

With BM=32 fixed and BK=8, BN has only 4 testable settings (tile dimensions must be powers of two; 96/160/192/224/384 error out directly):

| Item | Conclusion | Status |
|---|---|---|
| BN=64/128/256/512 → 1.224/0.768/0.483/1.165 | Unimodal, 256 is optimal | Measured |
| Tile dimensions must be powers of two | Non-powers of two report `tile dimensions must be positive powers of two` | Measured |
| Fix 32×256, n=256 and vary m: 17/34/68 tiles → 0.994/0.499/0.449 | A half-wave is 2× slower; adding parallelism after a full wave gives only ~10% | Measured |
| IR for 32×128 and 32×256 | Both are a single `mmaf`, 512 K-loop iterations, and `load A + load B + mma` executed in order, with no pipeline difference | Measured |
| 32×128 = 1.88 waves, 32×256 = 0.94 waves | Wave quantization can explain only about 6% | Calculable |
| 32×256 is 1.54× faster than 32×128 | Measured | Measured |
| Attribution of the remaining 1.5× | **Unproven**. Repeated reads of A land in L2 (A is only 8 MB, L2 is 32 MB), so DRAM behavior is the same for both; the IR `mmaf` is a logical instruction, and the hardware mma count is not necessarily halved. Resolving this requires SASS or hardware counters; ncu in local WSL reports `ERR_NVGPUCTRPERM` | Unproven |

> The two earlier estimates given in conversation — "A repeated reads ≈12% + mma issue ≈18%" — are **withdrawn**: the first used the wrong cache level,
> and the second relies on an unverified "10 cycles per instruction" assumption. Do not cite those two numbers.

## Pipeline

cuTile has no explicit software pipeline API; load/compute overlap for `mma` is scheduled automatically by the **CUDA Tile IR compiler**
(`optimization_hints` on `#[cutile::entry]` only exposes hints such as occupancy / CGA).
Thus "pipeline" in this comparison is not manual tuning but compiler default behavior; there is no manual-pipeline version to compare against.

## Methodology (not avoided)

- cuTile is the **Tile model** (`partition` + `mma`, CUDA Tile IR JIT), not structurally the same as this repo's SIMT per-thread kernel;
  this compares "two implementation models for the same problem".
- The official cuTile `gemm` kernel is used, with only tile shape changes and timing added; the kernel body was **not** modified, and no manual pipeline was written.
- cuTile's f32 `mma` uses the Tensor Core (TF32 or equivalent) path, while this repo's f32 is scalar FMA; this compares throughput only, not accuracy.
- Single card, single shape; changing cards or shapes requires re-measurement.
- No per-element correctness check: the official gemm kernel is used with only tile constants changed; the official `gemm.rs` includes its own verification path.

## Reproduction steps (WSL2)

```bash
sudo apt install -y cuda-toolkit-13-2          # 含 tileiras 13.2
git clone https://github.com/NVIDIA/cuda-rust ~/cuda-rust
export CUDA_HOME=/usr/local/cuda-13.2 CUDA_TOOLKIT_PATH=/usr/local/cuda-13.2
export PATH=/usr/local/cuda-13.2/bin:$PATH
# 在 cutile-rs workspace 内加带计时的 gemm example（形状 512×4096×512，tile 可参数化）
cd ~/cuda-rust/cutile-rs && cargo +1.99.1 run --release --example gemm_bench
```

## Environment notes

- Locally, `rust-toolchain.toml` pins 1.98.0, which is not preinstalled; `cargo +1.99.1` is used to bypass it (repo configuration unchanged).
- After installing `cuda-toolkit-13-2`, `update-alternatives` points to 13.2; if also running the cuda-oxide comparison,
  explicitly specify `CUDA_HOME=/usr/local/cuda-13.0`.
- This directory contains no executable project: cutile-rs depends on an external checkout and the CUDA Tile IR toolchain,
  and committing it would add heavy, non-reproducible dependencies; only readings and reproduction steps are recorded here.