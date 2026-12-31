# gpulib Vulkan backend × trit-gpu ternary matmul comparison

Same card, same shape, same **WGSL source**, same input and CPU expected values; only the backend changes:

| Path | Driver |
|---|---|
| **wgpu** | `crates/trit-gpu` existing path (wgpu 30 / naga 30 → Vulkan) |
| **gpulib** | `/d/KF/gpulib` native Vulkan backend (ash 0.38; WGSL → SPIR-V then directly builds command buffers) |

This is a **standalone workspace**, same pattern as [`../cuda-oxide-compare`](../cuda-oxide-compare):
depends on a local gpulib checkout, not in the main workspace, not in CI. The goal is to turn "how much difference can one backend swap make for the same ternary kernel"
into reproducible readings, not swapping backends on impression.

## Reproduce

1. Prepare a gpulib checkout, default path `../../../gpulib` (i.e. sibling to the trit checkout);
   if not there, edit the two `path` entries `gpulib-core` / `gpulib-vulkan` in `Cargo.toml`.
2. Run the comparison (default shape matches the readings in `crates/trit-gpu/README.md`):

```bash
cargo run --release -- --m 512 --k 4096 --n 512
```

Optional flags:

```text
--skip-wgpu    只跑 gpulib 路径
--wgpu-first   先跑 wgpu（GPU 时钟/温度会随负载爬升，换顺序排除单侧占便宜）
```

Timing methodology matches `trit-gpu`: warmup 20; 5 groups × 20 dispatches, median ns/MAC;
both sides wait uniformly after 20 dispatches (wgpu: 20 `queue.submit` + one poll;
gpulib: 20 `dispatch` accumulated into one command buffer + one `sync`).

## Measurements (RTX 4060 Ti, driver 616.92, 2026-11-17)

`m=512, k=4096, n=512` (1.07 G MAC). Two independent runs, **order swapped**:

| Kernel | gpulib ps/MAC | wgpu ps/MAC | gpulib/wgpu time ratio |
|---|---:|---:|---:|
| `main` (naive) | 1.910 / 1.800 | — | — |
| `main_tiled` (16×16) | 0.152 / 0.138 | — | — |
| `main_tiled2` (2×2) | 0.137 / 0.124 | — | — |
| `main_tiled4` (4×4) | 0.118 / 0.116 | — | — |
| `main_tiled2o3` (3-popc) | **0.121 / 0.113** | **0.103 / 0.103** | **1.10–1.17×** |
| `main_splitk` (split-K×4) | **0.124 / 0.125** | **0.110 / 0.102** | **1.13–1.23×** |

(The first number is gpulib-first, the second is wgpu-first.)

**Correctness**: all six kernels' read-back output is **element-wise equal** to the CPU bit-parallel expected values of `trit_gpu::matmul::Inputs`; both sides pass.

## Conclusion

1. **Integration itself holds**: trit-gpu's WGSL (dual-rail + `countOneBits`, including `workgroup` shared memory,
   `atomic<i32>` split-K) can be compiled to SPIR-V by naga 30 and executed as-is by gpulib's Vulkan backend,
   with results bit-identical to the CPU mirror. No need to rewrite a kernel for Vulkan.
2. **On this workload gpulib does not reproduce its own f32 conv 11.2% lead**: 3-popc is slower by about **10%**,
   split-K slower by about **13–23%**. This holds in both orderings, not caused by "the later side's GPU being hotter".
   gpulib README's 11.2% is `conv_tiled` (f32, shared-memory tile, different timing methodology)
   and cannot be extrapolated to ternary popc kernels—exactly why this comparison exists.
3. **The gap's source is not localized** (unproven section, see below). Two suspects:
   - gpulib's `dispatch` inserts a full `SHADER_WRITE →
     SHADER_READ|WRITE` barrier after each compute shader;
     wgpu splits 20 dispatches into 20 independent submissions, letting the driver decide synchronization granularity.
     If the barrier serializes adjacent dispatches, that lands right at the ~10% scale.
   - split-K zeroing differs: wgpu uses `Encoder::clear_buffer`; this project uses one extra gpulib
     dispatch (64-thread zeroing kernel). This is an implementation-level difference; split-K ratios cannot be read directly as
     "backend gap".
4. **This is not a general "gpulib is slower" conclusion**. Only one card, one shape, one set of ternary kernels;
   on f32 / convolution / resident-weight scenarios, gpulib's thin abstraction may still win. A general conclusion requires those workloads.

## Unproven section

- No GPU counter / SASS-level attribution (`ncu` on the local machine reports `ERR_NVGPUCTRPERM`);
  "barrier serialization" is only an explanatory hypothesis, not a proven cause.
- Did not compare gpulib's f32 `conv_tiled` path; that is the source of its README's 11.2%.
- Only tested one shape `512×4096×512`; on small shapes (e.g. `64×256×64`) dispatch overhead dominates,
  this project can run it, but the readings don't suit cross-backend comparison.
- The gpulib path currently covers only matmul; WF32 (ternary weights × f32 activations) and `dp4a` not wired.
- Depends on a local gpulib checkout path without a pinned version (gpulib has no git remote);
  readings correspond to the 2026-11-17 `D:/KF/gpulib` working copy.