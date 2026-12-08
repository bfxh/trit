# `trit-coopmat` — the cooperative-matrix ternary GEMM experiment

**Status: negative result.** The candidate is correct (0 mismatch on 18 shapes)
and 1.8x **slower** than the repo's fastest existing entry. See
`FINAL-REPORT.md` §14 for the full record. Nothing here changes the default
kernel order or any existing entry's output; this crate is a standalone
measurement harness.

Two things in §14 are worth reading before trusting any number here:

- **§14.4 retracts an earlier lower bound.** The "141 µs expansion cost" figure
  came from an ablation whose `all-off` rung compiled to a loop with an empty
  body, and which charged the global input reads to the expansion. The claim
  that "the expansion alone exceeds the gate line" was over-stated.
- **§14.7.1 records 2–3x outliers in the gate instrument itself**, clustered in
  the BA-order processes. The verdict is robust (the sign does not flip) but the
  percentage is not precise to better than a factor of two.

## What it measures

One process, one adapter, one queue, one descriptor set, one input set. Both
entries go through the identical submit path, so a paired comparison cannot be
explained by a difference in harness rather than in kernel:

| entry | source |
| --- | --- |
| `main_stripe_shuffle8` (baseline) | compiled at run time by naga from the repo's own WGSL, so it is byte-for-byte what `crates/trit-gpu` ships |
| `coopmat_gemm` (candidate) | `coopmat_gemm.comp` pre-compiled to SPIR-V and embedded in `src/coopmat_words.rs` |

Timing follows the repo's `batch_ns_per`: `Instant::now()`, then 20 separate
`queue_submit` calls, then one blocking wait. The output is filled with
`i32::MIN` (poison) before every timed batch and compared element-by-element
against the CPU bit-parallel oracle after it. `WARMUPS = 20` untimed submits per
entry, `ROUNDS = 5`.

The blocking wait is an empty submit carrying an unsignalled fence, not
`vkQueueWaitIdle` — the queue is FIFO, so the empty submit retires after every
earlier one, whereas a full device idle costs milliseconds on this driver and
would swamp a 20–86 µs kernel.

## Usage

```sh
trit-coopmat run      --shape 512x4096x512 [--order ab|ba] [--spv FILE]
                      [--bm N] [--bn N] [--sgr N] [--sgc N] [--tn N]
trit-coopmat verify   --shape 512x4096x512
trit-coopmat dump     --shape 32x64x35      # full got/want matrices as JSON
trit-coopmat configs                       # every coopmat shape the adapter has
trit-coopmat summarize a.jsonl b.jsonl c.jsonl d.jsonl
```

`--shape` is `MxKxN`, matching `Inputs::generate(m, k, n)`.

`dump` and `configs` are diagnostics. `dump` exists because a mismatch pattern
is what identified the driver constraint in §14.3.1; `configs` is how the
component types in §14.5 were enumerated.

Set `TRIT_SKIP_VERIFY` to suppress the mismatch checks. Ablation runs
deliberately produce garbage and need it. **Never set it for a gate run.**

## The gate

Four independent processes in AB/BA/BA/AB order, strictly one at a time — a
concurrent process contends for the same adapter and invalidates every sample.

```sh
./run-gate.sh 512x4096x512 1024x4096x1024
trit-coopmat summarize results/512x4096x512-p{1,2,3,4}-*.jsonl
```

`summarize` pools the `pair` events of all four files and requires 20 pairs,
>= 15 wins, paired median <= -33.3% and zero exactness failures. It exits
non-zero when the gate is red.

## Regenerating the candidate

naga 30 has no cooperative-matrix support, so the candidate is pre-compiled
with shaderc 0.10 (glslang with `GL_KHR_cooperative_matrix`):

```sh
glslc --target-env=vulkan1.3 -fshader-stage=compute \
  -DBM=32 -DBN=32 -DSGR=2 -DSGC=2 -DTN=16 -DWGSIZE=128 \
  -o coopmat_gemm.spv coopmat_gemm.comp
```

then convert `coopmat_gemm.spv` to the `pub static COOPMAT_GEMM: [u32; N]`
array in `src/coopmat_words.rs`.

The macros must agree with `Tile::DEFAULT` in `src/spv.rs`. `main` refuses a
module whose declared `LocalSize` disagrees with the tile, and the full-matrix
readback catches the rest.

## Expansion: byte vs word granularity

`coopmat_gemm.comp` expands each 32-trit word to 32 bytes in workgroup memory.
The first version issued four `uint8_t` shared stores per invocation. A 32-bit
store carries the same 32 bytes in one instruction, and `coopMatLoad` accepts a
`uint[]` source for a `uint8_t` matrix, so the tile is declared `uint` and one
nibble is spread to four bytes in registers:

```glsl
uint spread4(uint v) { return (v * 0x204081u) & 0x01010101u; }
```

Bit `i` of the nibble lands at `i + 7k` for `k` in 0..3; `|i - i'| <= 3 < 7`, so
no two copies collide and the mask selects exactly one per byte.

Measured at `512x4096x512`, three independent processes each:

| expansion | µs |
| --- | --- |
| byte-granular | 220.00 / 227.26 / 228.44 |
| word-granular (shipped) | 150.96 / 159.40 / 159.74 |

`coopMatLoad`'s `offset` and `stride` on a `uint[]` source are in **elements**,
not bytes — the full-matrix readback is what established that.

## Driver constraints found on this adapter

Two, both worked around in `coopmat_gemm.comp` and both documented at the site:

1. **SINT8 cooperative operands are zero-extended** — `-1` reads back as `255`.
   Trits are therefore re-centred to `{0,1,2}` as `a' = 1 + p - n` and corrected
   with `sum a_k b_k = sum a'_k b'_k - sum a_k - sum b_k - K`, where
   `K = words*32` (tail words are zero on both rails, so each padded position
   still contributes `1*1`).
2. **A RowMajor cooperative store into a storage buffer needs every element
   address 8-byte aligned.** With row stride `p.n` and a base of `r0*p.n + c0`
   (both multiples of 16) the address parity is exactly `n`'s parity; measured
   30/30 odd `n` failed and 30/30 even `n` were exact. Odd strides take the
   shared-memory staged epilogue instead.

`cooperativeMatrixRobustBufferAccess` is **off** on this adapter, so an
out-of-range cooperative access faults the device rather than clamping. Edge
tiles are therefore staged through workgroup memory and copied out element by
element.
