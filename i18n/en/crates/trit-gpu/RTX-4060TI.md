# RTX 4060 Ti recheck: direct micro-blocks and column mapping

This record answers a concrete question: does the 8×8 direct micro-block that won on software Vulkan (llvmpipe) still hold on a real RTX 4060 Ti.

## Conclusion

No. Two independent process runs on the 4060 Ti gave:

- `main_reuse_r8c8` (8×8) vs `main_stripe_solo`: **3/20, 4/20 wins, paired median +7.07%, +8.41%**, i.e. slower than Solo.
- `main_reuse_r8c4` (8×4) vs the same Solo: **19/20, 20/20 wins, paired median −9.80%, −11.07%**, meeting the bar of two independent reruns, at least 15 wins each, change ≤−2%.
- `main_reuse_r4c8` (4×8): both independent processes 16/20 wins, **−4.26%, −3.45%**; right direction but weaker than 8×4, and no multi-shape data, backup only.
- `main_reuse_r8c4` directly vs `main_reuse_r8c8`: **17/20 wins, −16.13%**.

So on this card **8×4** should be the primary candidate for direct micro-blocks, but only on shapes that pass the whitelist in the multi-shape records; 8×8 cannot be treated as a direct continuation of the software-backend ranking.

## Device and commands

- GPU: NVIDIA GeForce RTX 4060 Ti 8 GB, Vulkan, driver 616.92, subgroup 32.
- Build: `cargo build --locked --release -p trit-gpu --features gpu --example mask2_lab`
- Control: `mask2_lab.exe confirm-duel main_stripe_solo main_reuse_r8c4 --rtx`
- 8×8: `mask2_lab.exe confirm-duel main_stripe_solo main_reuse_r8c8 --rtx`
- 4×8: `mask2_lab.exe confirm-duel main_stripe_solo main_reuse_r4c8 --rtx`
- 8×4 vs 8×8: `mask2_lab.exe confirm-duel main_reuse_r8c8 main_reuse_r8c4 --rtx`
- Correctness: `mask2_lab.exe verify-reuse --rtx`

## Raw results

Negative values mean the candidate is faster than baseline; "wins" is the number of the 20 paired samples where the candidate was faster.

| Candidate vs `main_stripe_solo` | Process | wins/20 | Paired median change |
|---|---:|---:|---:|
| `main_reuse_r8c8` (8×8) | 1 | 3 | **+7.07%** |
| `main_reuse_r8c8` (8×8) | 2 | 4 | **+8.41%** |
| `main_reuse_r8c4` (8×4) | 1 | 19 | **−9.80%** |
| `main_reuse_r8c4` (8×4) | 2 | 20 | **−11.07%** |
| `main_reuse_r4c8` (4×8) | 1 | 16 | **−4.26%** |

| Candidate | Baseline | wins/20 | Paired median change |
|---|---:|---:|---:|
| `main_reuse_r8c4` | `main_reuse_r8c8` | 17 | **−16.13%** |

Rerun on the merged current main baseline, same direction:

| Candidate vs `main_stripe_solo` | wins/20 | Paired median change |
|---|---:|---:|
| `main_reuse_r8c4` (8×4) | 19 | **−11.19%** |
| `main_reuse_r8c8` (8×8) | 3 | **+7.71%** |

Every round outputs `strict_4060ti=true` and `all_blocks_below_0_129ps=true`. Passing the absolute target line does not equal beating the baseline: 8×8 also passes the absolute line but is still slower than Solo.

## Correctness

`verify-reuse --rtx` covers four direct micro-blocks and multiple shapes (including 1×1×1, odd sizes, 4095/4096 boundary, 64×4095×65, etc.), running **784 full-matrix checks, 0 mismatches**. So the performance differences above are not produced by a wrong kernel.

## Explanation and boundaries

The bundle's `solo-layout-report.md` already hints: 8×8 has 64 i32 accumulators per thread; a 512×512 output only forms 64×64 workgroups (each workgroup outputs 64×64), easily limited by registers and occupancy on a real GPU; llvmpipe's register/occupancy model differs from real graphics cards.

These results support this explanation but do not yet prove causality: proving it needs register usage, occupancy, or hardware timer data for 8×4/8×8. What is certain now is **the performance phenomenon** and **correctness**, not "register pressure is the sole cause".

## Recommendations

1. Do not make 8×8 the default replacement for all backends just because it was fastest on llvmpipe.
2. On the 4060 Ti / real Vulkan path, use `main_reuse_r8c4` on shapes that pass the whitelist; keep 8×8 as a software-backend candidate or optional implementation.
3. 4×8 now has a second independent process (16/20, −3.45%); still backup only; no multi-shape evidence, not a primary candidate.
4. Fixed 8×4 split-K=1/2/4 and multi-shape records in [`RTX-4060TI-MULTISHAPE.md`](RTX-4060TI-MULTISHAPE.md): 8×4 only passes on 512×4096×512, 512×2048×512, 1024×1024×1024; 256×4096×256 is a negative result; split-K only passes on some shapes, all opt-in whitelist only.

All of the above are opt-in experimental entries and do not change the existing default kernel selection.