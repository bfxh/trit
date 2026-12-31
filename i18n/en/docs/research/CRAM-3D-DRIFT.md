# CRAM + 3D drift: S-tier task package

> Status: **design, not started**. Starting point `main` @ `e33b92ad`.
> External background (verified): CRAM = [arXiv:2611.17309](https://arxiv.org/abs/2611.17309)
> (Hoover et al., 2026-11-12), a learned version of the Hopfield & Tank energy, Sudoku-Extreme 99.996%,
> Maze-Unique 100%, single-card training 42/132 ms. The drift model (1-NFE) **has no specific paper named**;
> this package uses "one-step generator of an attractive/repulsive force field" as a generic term.

## 0. One sentence

Treat CRAM's energy function as a "physical referee" for a 3D generative drift model: use energy to veto clipping/fractured intermediate states,
use rotation-invariant energy to avoid symmetrization, use energy-guided friction to stabilize training. Do the **2D minimal slice** first, not 3D directly.

## 0.5 Existing assets (don't write a generator from scratch)

`/d/KF/driftnet` already has a Rust ternary **1-NFE generator** and training:

- `crates/driftnet`: inference (ternary quantization, 2-bit packing, `trit-ops` dual-rail GEMV, WGSL GPU kernel);
- `crates/qat`: training (STE + patch SWD + hinge, default `trit-grad` backend);
- `crates/trit-grad`: ternary-specific backward engine;
- The current task is CIFAR-10 32×32, training/inference all Rust, reusing `trit@fe93a76`.

So M0b is **not "write a generator"**, but modifying driftnet's output head/data and loss: replace 3×32×32 with
2D trajectory point sets (or 3D point clouds), add CRAM energy term into `crates/qat`'s loss; inference side can do
"generate N, pick the lowest-energy" post-hoc filtering.

## 1. Problems and hypotheses

Three pain points of 1-NFE drift models on 3D generation: rotational symmetry, mode collapse/physical infeasibility, training instability.
This package only tests three machine-judgeable hypotheses:

| ID | Hypothesis | Criterion |
|---|---|---|
| H1 | Energy veto raises physical feasibility rate | **≥10 percentage points** over no-energy baseline |
| H2 | Rotation-invariant energy reduces symmetrization cost | Training steps or wall-clock **decrease** at fixed seed |
| H3 | Energy-guided friction stabilizes training | Loss curve has no explosion (no inf/NaN) at fixed seed |

## 2. Minimal slice (M0: 2D, don't touch 3D)

- **Data**: 2D obstacle trajectories (self-generated, 8×8 grid start/end, BFS exhaustible); small-molecule 2D conformations (public data, M1 later).
- **Generator**: 1-NFE drift model (D-dim point sets, attraction/repulsion kernels), runnable on CPU.
- **Energy**: CRAM-style Hopfield energy + three constraint terms (no clipping, no fracture, rotation invariant).
- **Three arms**:
  - A: no energy (baseline)
  - B: post-hoc filtering (generate N, pick lowest energy)
  - C: energy penalty during training
- **Metrics**: physical feasibility rate, mode coverage rate (unique trajectories/modes), Chamfer/Hausdorff distance to real trajectories,
  training/inference time.

## 3. Acceptance (machine-judgeable)

- **Independent oracle**: 2D grid shortest paths exhaustively enumerated with BFS, point by point `DIFF=0`; energy readings for ±90° rotations
  bit-identical (property test).
- **Property tests**: rotation invariance, translation invariance, monotonic energy decrease at fixed step size.
- **Performance budget**: M0 single-core CPU ≤5 minutes to finish 3 arms × 3 seeds; GPU not required.
- **Negative results registered**: if any of H1/H2/H3 fails, write it into `docs/research/CRAM-3D-DRIFT-RESULTS.md`.
- **Gate**: H1 physical feasibility gain ≥10 percentage points, and at least one of B/C has coverage not worse than A.

## 4. Deliverables

- This file (design).
- `docs/research/CRAM-3D-DRIFT-RESULTS.md` (readings + unproven section).
- `benchmarks/cram-drift-2d/` (standalone workspace, not in CI): Rust implementation + Python baseline for alignment only.
- Data generation scripts (fixed seed, reproducible).

## 5. Off-limits

- No 3D generation (NeRF / Gaussian / mesh) until M0's H1 holds.
- Do not substitute an external pretrained model for the generator.
- Do not deliver Python training artifacts (Python only as alignment baseline).
- Do not claim "physically feasible" without an independent oracle.

## 6. Failure fallback

- Any M0 arm misses the bar: stop, write negative result, do not enter 3D.
- Energy design can't achieve rotation invariance: fall back to the "post-hoc filtering" baseline, record the gap.

## 7. Milestones

| Stage | Content | Acceptance |
|---|---|---|
| M0a | 2D trajectory data + BFS oracle | Exhaustive `DIFF=0` |
| M0b | Reuse driftnet's Gen/qat, swap 2D trajectory output + energy term | Original CIFAR readings don't regress; 2D trajectory BFS oracle DIFF=0 |
| M0c | CRAM energy + three arms | H1/H2/H3 readings |
| M0d | Creativity mechanism: process/product decoupling (primer layering + masked decoding), see [`CRAM-3D-DRIFT-CREATIVE.md`](CRAM-3D-DRIFT-CREATIVE.md) | E1 masked decoding feasibility ≥90%; E2 primer novelty +20% |
| M1 | Small-molecule 2D conformations | Same metric set |
| M2 | 3D extension (only if M0 passes) | Design separately |

## 8. Difficulty and effort

- Difficulty: **S** (all four gates: independent oracle / property tests / performance budget / negative-result registration).
- Estimate: M0 2–3 weeks (one person), M1 +1 week, M2 separate.
- Relation to trit mainline: **weak** (continuous energy vs ternary discrete); borrowing "energy descent + early stopping + interpretability".

## 9. Unproven section

- The specific drift-model paper is unnamed; "1-NFE attraction/repulsion" comes from the user's description, original text unverified.
- CRAM's original paper only does Sudoku/Maze, no 3D generation; "energy referee" is extrapolation.
- Whether a single 4060 Ti can support M1's molecular data is unverified.
- The task package itself has no code; generator/training live in `/d/KF/driftnet`; M0b is modification, not from scratch.
- driftnet's "drift" is kernel drift/MMD+SWD, not the 3D drift paper described by the user; the two only align at the "1-NFE" layer.