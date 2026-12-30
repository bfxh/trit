# Reproducing the sparse fact-table reader of "Weight-Space Programming Doesn't Need Transformers"

Paper: [alphaXiv:2611.weight-space-programming-associative-memory](https://www.alphaxiv.org/abs/2611.weight-space-programming-associative-memory)
(Hyunjong Ok, Jaeho Lee / POSTECH)
Code: [effl-lab/Weight-Space-Programming](https://github.com/effl-lab/Weight-Space-Programming)

The paper's core claim: when an LLM hand-writes weights directly without gradients, the Transformer's two premises (suitable for gradient training,
suitable for GPU dense matrix multiplication) no longer hold; three frontier LLMs under free design all converge to **sparse fact table + fixed reader**,
reaching at most 54.4% on ARC, with about 1,800× fewer parameters than the best Transformer written by the same LLM.

This project reproduces only one piece of the **reader**: reimplementing the paper repo's Claude Opus 5.5 generation-5
`mem_assoc2` model (second-order associative memory) in Rust, getting readings consistent with the paper on the 3,530 ARC test questions,
and locating the inconsistent part to a specific cause.

## Reproduction results

Model: `models/opus/mem_assoc2_g5-arc_blind_K0_r0`, ARC-Easy + ARC-Challenge test, 3,530 questions.

| Implementation | accuracy | answered |
|---|---:|---:|
| paper `result.json` | 0.5237252124645893 | 0.9798866855524079 |
| **Rust reproduction (this project)** | **0.5240084985835695** | **0.9798866855524079** |
| Python deterministic tie-breaking reference | **0.5240084985835695** | 0.9798866855524079 |

**Rust is bit-identical to the deterministic Python reference; differs from the paper by 3 questions (3 of 3530, 0.085 percentage points).**

The cause of the difference is located, not an implementation error: the paper's `arch.py` uses `torch.topk(qb, 16)` to pick the 16 strongest
concepts for a question, and `torch.topk` makes no order guarantee for **tied values**. In this model many common words' idf is clipped at **0.8**,
so ranks 13–16 are often a group of tied 0.8 concepts; which of these tied concepts `torch.topk` picks depends on
PyTorch internals, not portable semantics.

- Questions 47 / 64 / 946 are all 3 differing questions;
- In all three, ranks 13–16 fall in the 0.8 tied group;
- Replacing `torch.topk` with a deterministic rule "value descending, ties by concept id ascending" makes the Python reference's
  accuracy **0.5240084985835695**, exactly the same as Rust.

That is: **the paper's 0.5237 relies on an undefined tie order of `torch.topk`; under a deterministic rule it is 0.5240.**
The 3-question difference does not affect the conclusion "sparse table + fixed reader can reach ~52%", but shows the paper reading is not bit-reproducible.

## Reproduction steps

### 1. Get the paper repo and ARC data

```bash
git clone --depth 1 https://github.com/effl-lab/Weight-Space-Programming
# ARC 的 parquet 放进 HF 缓存布局：
#   $HF_HOME/hub/datasets--allenai--ai2_arc/snapshots/<rev>/ARC-Easy/{test,validation}-*.parquet
#   $HF_HOME/hub/datasets--allenai--ai2_arc/snapshots/<rev>/ARC-Challenge/{test,validation}-*.parquet
```

### 2. Export weights with Python (alignment baseline, not part of deliverable)

```bash
cd Weight-Space-Programming
HF_HOME=<你的 HF_HOME> PYTHONPATH=. \
  python <本工程>/python/export_baseline.py \
  models/opus/mem_assoc2_g5-arc_blind_K0_r0 <输出目录>
```

Outputs: `weights.npz` (concept / idf / A / row_ids / row_w / mix, value-identical with `build.build()`)
and `arc_test.npz` (q / o / y).

### 3. Run the Rust reproduction

```bash
cd <本工程>
cargo run --release -- <输出目录>/weights.npz <输出目录>/arc_test.npz
```

Expected output:

```text
概念 4324｜词表 46165｜二阶表 4194304×16｜测试题 3530
accuracy 0.5240084985835695｜answered 0.9798866855524079｜a n=3530
```

Generation-1 `mem_assoc2`'s second-order table is 4,194,304×**40**, run the same program with env var `WSP_R=40`.

### 4. Compare with paper and deterministic reference

```bash
# 论文原始实现（torch.topk）
python <本工程>/python/dump_logits.py models/opus/mem_assoc2_g5-arc_blind_K0_r0 <输出目录>
# 确定性 tie-breaking 的 Python 参考
python <本工程>/python/eval_det_topk.py models/opus/mem_assoc2_g5-arc_blind_K0_r0 <输出目录>
```

## Ternarization experiment (2026-11-17)

Env vars: `WSP_QUANT=sign|sign_row|threshold`, `WSP_QUANT_ROW` (second-order table separate override),
`WSP_QUANT_TARGET=a|row|both`, `WSP_QUANT_TAU=<τ>`. ARC test 3,530 questions, unquantized baseline **52.4008%**.

**Crude whole-table sign ternarization collapses:**

| Scheme | accuracy | vs baseline |
|---|---:|---:|
| `A` only, whole-table sign | 46.6856 | −5.72 |
| `A` only, per-row sign | 47.0822 | −5.32 |
| second-order table `row_w` only, per-row sign | 52.0042 | −0.40 |
| both sign-ternarized | 46.7705 | −5.63 |

**But threshold ternarization recovers most of the loss** (`A` only, threshold `τ·max|row|`, below threshold set to 0 first):

| τ | 0.0 | 0.05 | 0.1 | 0.2 | 0.4 | 0.6 |
|---|---:|---:|---:|---:|---:|---:|
| accuracy | 46.2748 | 51.4164 | 51.9122 | **52.2592** | 51.1898 | 49.4051 |

τ=0.2 loses only **0.14 points**; answered drops from 97.99% to 94.14% (unanswered guessed 1/4 per paper caliber).

**Usable combination**: `A` threshold ternarization (τ=0.2) + second-order table per-row ternarization → **51.8697% (−0.53 points)**.
The second-order table is the bulk of weights (4,194,304×16 f32 ≈ 268 MB), after ternarization each row needs only a sign bit + one scale.

**Conclusion**: ternarization is not a "can it" question, but "where to put the threshold". `A`'s magnitude information is load-bearing —
zeroing weak associations before signing drops loss from 5.3 points to 0.14 points; the second-order table bears almost no load, can be signed directly.

**Unproven**: τ only swept 6 points; scale uses per-row mean, not learned; actual sparsity and memory usage after zeroing `A` not counted;
did not wire this ternary table into `trit-gpu`'s dual-rail kernels for a real GPU reader comparison.

## Timing (CPU / GPU)

Rust release, 3530 questions (excluding reading npz and building):

| Version | Time | accuracy | Note |
|---|---:|---:|---|
| CPU (`select_nth_unstable_by`) | 136.70 ms | 52.4008% | top-16 does selection only, not full sort |
| GPU preprocessing (CPU side, old) | 30.41 ms | — | superseded by GPU preprocessing below |
| **GPU end-to-end (GPU preprocessing + reader)** | **14.53 ms** | **52.4292%** | all on GPU |
| GPU kernel (thread 0 serial second-order, f32) | 7.34 ms | 52.3725% | previous version |
| **GPU kernel (120-thread parallel second-order, f32)** | **3.34 ms** | **52.4292%** | median of 5 |
| **GPU kernel (parallel + ternary `row_w`)** | **3.09 ms** | **52.1176%** | `row_w` 268 MB → 48 MB |
| GPU kernel (u16 `row_ids`, f32) | 3.33 ms | 52.4292% | `row_ids` 268 → 134 MB |
| GPU kernel (u16 `row_ids` + ternary `row_w`) | 3.77 ms | 52.1176% | ternary path 22% slower |

`--gpu` uses wgpu compute for the reader: CPU first computes top-16, pair row indices, qb bitmap, option concept table,
GPU kernel only does second-order/first-order reading and scoring. Data upload (~500 MB) not counted in time.

- **Parallel second-order compresses GPU kernel from 7.34 ms to 3.31 ms (2.2×)**; **5.4×** faster than the paper's 18 ms (RTX 3090).
  The paper's caliber does not separate topk, our 3.31 ms also excludes CPU preprocessing and upload.
- Second-order uses 120 threads each handling a pair, accumulation via `atomic<i32>` fixed point (now ×2^18, previous ×2^16).
  Max error **1.7e-4** (6.4e-4 at 2^16), 11–12 questions flipped; accuracy 52.4292% (f32) /
  52.1176% (ternary), ±0.1 points from CPU reference — flipped questions include both right and wrong, not one-way degradation.
- Ternary `row_w`'s 5.6× memory gain did not become time gain (3.31 → 3.34 ms),
  showing after parallelization the bottleneck is no longer table bandwidth.
- **`row_ids` compressed to u16 (two ids packed into one u32): 268 → 134 MB.** f32 path on par (3.33 ms),
  ternary path **22% slower** (3.09 → 3.77 ms) — unpacking bit ops' instruction cost exceeds saved bandwidth,
  and the ternary path was not bandwidth-bound anyway. A negative result: memory saving works, speedup does not.
- **Moving topk/encoding to GPU**: `prepare.wgsl` generates top-16, pair row indices, bitmap and option table directly from q/o,
  end-to-end **14.53 ms** (prepare kernel + reader), **2.3×** faster than old CPU preprocessing 30 ms + GPU 3.3 ms ≈ 33 ms.
  prepare's top-16 is still single-thread linear scan, the bulk of remaining time.
- **Parallel top-16 is a negative result**: 128 threads each scan 34 concepts + thread 0 reduces 2048 candidates,
  end-to-end 14.53 → **16.37 ms** (13% slower). Shared memory grows 17 KB to 33 KB, occupancy
  drop offsets parallel gain; tie order also changed (max error 11.6, accuracy still 52.4008%). Reverted.
- **Two-stage reduction is also a negative result**: stage writes 120×16 entries/question (54 MB) + segmented reduction,
  end-to-end 14.53 → **24.87 ms** (71% slower). Slightly better precision (6.1e-5 vs fixed-point 1.7e-4),
  but 54 MB intermediate read/write + 866M comparisons far more expensive than `atomic<i32>`. Reverted.

## Cross-model verification (three writers)

Same program runs `mem_assoc2` for three writers (`WSP_R` set to model's R):

| writer | C | R | Paper | CPU | GPU (full pipeline) | GPU time |
|---|---:|---:|---:|---:|---:|---:|
| opus | 4324 | 16 | 52.3725% | 52.4008% | 52.4292% | 14.53 ms |
| sol | 4293 | 64 | 45.5949% | 45.6516% | 45.5666% | 16.41 ms |
| astra | 4962 | 57 | 47.4079% | 47.4363% | 47.4646% | 19.22 ms |

- CPU vs paper 0.03–0.06 points, all top-16 tie order; GPU vs CPU 0.03–0.09 points
  (4–6 questions flipped, max logits error 2e-5–5e-5).
- Reader does not hardcode shape: H/R read from weights (`WSP_R`), pair row index uses runtime `h` mod;
  shared array cap 5120, covering 4293–4962 concepts.
- Ternary `row_w` supports only R ≤ 32, only opus takes ternary path.

## Determinism (serial second-order, `WSP_SERIAL=1`)

Atomic accumulation order is nondeterministic, the main source of CPU↔GPU error. Change second-order to thread-0 serial (fixed pair order):

| Version | Full pipeline | Max error | accuracy |
|---|---:|---:|---:|
| atomic fixed-point (default) | 14.53 ms | 1.7e-4 | 52.4292% |
| **serial f32 (`WSP_SERIAL=1`)** | 19.17 ms | **3.1e-5** | 52.3725% |

Error drops **5×**, cost is **+32%** time. After unifying top-16 ordering (CPU sorts by value desc, id asc after select)
and option order (GPU by concept id asc), **prediction differences 14 → 0 questions**, accuracy fully identical
(52.4008%), logits max error 3.1e-5, 21.24 ms.

Last link checked: changing CPU top-16 to exactly the same linear scan as GPU (value desc, smaller id first) leaves error unchanged;
CPU switching to `mul_add` to simulate FMA instead increases error (6.1e-5) and is 3× slower — **GPU is not FMA**,
remaining 3.1e-5 is GPU's f32 intermediate precision.

**Q11 fixed-point version (`WSP_FIXED=1`) is a negative result**: 22.22 ms, logits error **5.9e-3** (190× worse than f32 serial
3.1e-5), predictions still 0 differences. Cause: Q11 quantization loss (1/2048) larger than f32 difference; WGSL does not support
`i64`, option dot products cannot be integerized. **Under current WGSL limits bit-wise logits are infeasible; prediction level already 0 differences.**

## Engineering boundaries

- **Rust implements only forward + evaluation**; `kb/*.txt` → weight compilation stays in Python `build.py`.
  Deliberate: `build.py` is the paper's alignment baseline (lemmatization, idf, first/second-order tables, negation rules ~1,000 lines),
  pin the reader's per-question consistency first, then decide whether to move compilation to Rust.
- Only reproduced `mem_assoc2` (one branch of the given architecture), not the `free*` three writers' self-designed architectures;
  the paper's 54.4% comes from `free5`, its `arch.py` is another forward, needs separate porting, not done here.
- Did not reproduce the paper's **17× GPU inference speed**: that needs same-caliber comparison with a same-size Transformer,
  the paper's Transformer side uses random-weight timing; not wired here.
- Did not do ternarization in this project. The paper's sparse table is f32/text concepts; turning it into trit dual-rail ternary representation
  (and deleting a row = clearing a bit's full locality exhaustion) is next step, outside this project.
- This project is an independent workspace, not in main workspace, not in CI; depends on local paper repo checkout and ARC parquet.