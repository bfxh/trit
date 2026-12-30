# CRAM + 3D drift: plugging "creativity" into the drift model (M0d-CREATIVE)

> Status: **E1 run (feasibility rate 0% → 100%, diversity 4 → 31); E2 judged invalid (tenth item);
> E3 run (eleventh item: direction reproduced, zero gain)**. Basis is
> [`CRAM-3D-DRIFT-RESULTS.md`](CRAM-3D-DRIFT-RESULTS.md)'s negative results, and the eleventh item's
> correction to "feasibility rate always 0" — that 0% comes at least partly from `patch_adv`'s discriminator imbalance,
> under the same config `patch_swd` has 43–44%.
> This document organizes a set of references provided by the user into implementable mechanisms; the core is **Creative Priming's
> "decoupling process from product"**: reward no longer the product, but "the process that produces the product".
> Reference entries verified as far as possible; ones that could not be verified are explicitly marked in the §1 table.
>
> E2 measured (`crates/qat/src/primer.rs`, 3000 steps, generator frozen throughout): **judged invalid** —
> 2048 samples (1024 each with/without primer, including σ=0.05/0.23/0.5 three noisy calibers) feasibility rate all 0%;
> the 11.7% in the training log is a single-step phenomenon under training caliber (trit + batch BN), not reproducible under evaluation caliber
> (burn + running stats). See RESULTS tenth item, including the caliber consistency lesson.

## 0. One sentence

What the drift model lacks is not capacity nor a conditioning path (conditioning already gets used, changing goal changes output 83%),
it lacks **pulling the "process" out of the "product"**: let a small primer model decide "where to go",
let the generator/decoder decide "how it looks", and reward flows back only to the primer.

## 1. Reference list (relation to the drift model)

| # | Source | Core conclusion | Direct use for the drift model | Verification |
|---|---|---|---|---|
| R1 | **Creative Priming: Decoupling Process from Product to Escape the Creative Paradox** (Alon Albalak et al., [arXiv:2611.11740](https://arxiv.org/abs/2611.11740), 2026-11-09) | Creativity paradox: learning to repeat past successful products makes those products easier to reproduce, which suppresses creativity instead. Solution is training a **priming model** to generate primers, and using GRPO to reward "whether the primer-induced response is novel/high-quality/diverse" — reinforcing the **process** not any specific product | Main mechanism (§2 P1): reward "how the path was found", not "what a path looks like" | Verified (arXiv page) |
| R2 | **Replicating and Extending Weight-Space Programming** (Roksana Goworek et al., [arXiv:2611.21449](https://arxiv.org/abs/2611.21449), 2026-11-16) | Frontier LLMs can read/write small-network weights; "reading weights" is basically "reading the input-layer layout" — can tell which game is played, but cannot say the rules | Falsifiable prediction (§3 E3): **where the conditioning code sits in the input layer** affects how much it is read; we measured "cond columns at the tail, changing goal changes output only 17% (no penalty)/83% (with penalty)", which can serve as the positional control | Verified |
| R3 | **Sparse Reward Subsystem in Large Language Models** (Guowei Xu et al., [arXiv:2602.00986](https://arxiv.org/abs/2602.00986), NeurIPS 2026) | Reward-related info concentrates in sparse neurons: **value neurons** encode state value, **dopamine neurons** encode step-wise TD error | Primer training reward design (§2 P1): value = energy (existing `traj_energy`), dopamine = within-group relative advantage (GRPO normalization), matching "energy as judge, within-group comparison as signal" | Verified |
| R4 | **Erin's masked decoding experiment** (tweet/personal experiment, **no formal paper**) | Use masks to block tokens violating length constraints, thus controlling the geometric shape of Gemma 3 12B generated text | Mechanism P2: move "connectivity" from loss to **decoding mask** — only cells 4-adjacent to lit cells may be lit, feasibility becomes a structural guarantee | **Not verified** (no paper to check) |
| R5 | **Hypertune** ([github.com/Hyperstitioncc/Hypertune](https://github.com/Hyperstitioncc/Hypertune), allegedly) | Soft prompt + coexisting adapters for personalized fine-tuning: RL effect comparable to LoRA, 100–500× fewer parameters, 75% lower inference cost | Mechanism P3: primer as tiny adapter/input bypass, **freeze the ternary backbone**; multiple primers coexist = one primer per `--goal`/style | **Not verified** (local machine refused to fetch `api.github.com`, repo and numbers unseen) |
| R6 | **Bayesian efficient coding** (Il Memming Park, Jonathan W. Pillow et al., [PLOS Comput Biol](https://doi.org/10.1371/journal.pcbi.1014894)) | Unifying Bayesian brain and efficient coding: optimize the **posterior distribution** not the likelihood function | Theoretical footnote (§4): we kept using likelihood-type objectives (SWD matching training distribution) to force structure, which explains "constraint terms drowned by SWD"; weights should move from likelihood to posterior/energy | Verified (DOI reachable) |

## 2. Three implementable mechanisms

### P1 (main proposal) two-level generation: primer → drift generator

Current form is `fc([z(128), goal_onehot(64)])` producing 32×32 in one step. Change to:

```text
ε ~ N(0, I)  ──┐
goal ──────────┴→ primer P(·) → π ∈ R^d (d = 16)
                                │
z ~ N(0, I) ──┐                 │
goal ─────────┼→ 生成器 fc([z, goal_onehot, π]) → 32×32
```

- `π` is a "process code": starting direction, turning preference, path density and other **policy** quantities, containing no concrete pixels;
- `cond` expands from 64 to `64 + d` (existing `--cond` path reused directly, `fc` width 192 → 208, negligible cost);
- Training in two steps:
  - **A (freeze generator)**: sample K `π` per goal, pair each `π` with G random `z` to generate images,
    reward `R = w_f·可行(能量=0) + w_n·新颖(到训练集最近邻距离) + w_d·多样(组内两两距离)`,
    **standardize within group into advantage**, then update primer with REINFORCE/GRPO. Generator not updated.
  - **B (optional)**: retrain generator conditioned on `π` (or train only a tiny adapter, see P3), teaching it to "render by π".

Why this bypasses the nine negative-result traps: all negative results are "same network + same loss with added constraints" —
constraint gradients drowned by SWD, and reinforcing specific products (vertical lines). P1 moves reward to the **process**, the product side is affected only by
"conditioning", not pulled directly by reward, so it will not collapse to a single form.

### P2 masked decoding: connectivity from loss to decoder

The cleanest discrete-structure implementation of R1's "process/product" decoupling is **masked decoding** (R4's approach):

- 8×8 binary grid, decide whether to light each cell in BFS order;
- Each step's mask allows only cells "4-adjacent to lit cells" → sampled result is **naturally connected**;
- Endpoint constraint: require last lit cell = goal (or stop BFS at goal) → "start→goal connected" holds structurally.

This step aligns directly with the nine negative results: **constraints should not live in the loss**. Masked decoding turns feasibility rate from "learned"
into "decoded", expected to reach ~100% directly (limited by BFS reachability).

The risk is obvious: with masking alone, paths degenerate into repetitions of the BFS shortest path (diversity collapses to 1). So P2 must be paired with P1:
**feasibility guaranteed by mask, diversity supplied by primer** (which equal-length path to take, density, detour style).

### P3 tiny adapter hosts the primer

The primer does not retrain the ternary backbone (R5): freeze generator, inject `π` via input bypass/soft prompt.
Benefits: parameter count 2–3 orders of magnitude smaller than full retraining, multiple primers coexist (one per goal or style),
at inference "select primer" = select style; this also lets P1's stage A run many rounds on a single GPU.

## 3. Minimal experiments (machine-decidable)

| ID | Change | Criteria | Cost |
|---|---|---|---|
| **E1** | P2 alone: add masked decoding to `qat select` (no retraining) | Feasibility ≥90% (vs current 0%); also report "number of distinct paths" to see how far diversity degrades | **Run**: feasibility 0% → 100% (structural guarantee); diversity decided by loss — `patch_swd` 61/64 (225 at n=256), `patch_adv` 11/64 (twelfth item) |
| **E2** | P1+P3: `d=16` primer, frozen generator, GRPO 2k steps | Feasibility ≥90% and within-group novelty (distance to nearest training neighbor) ≥20% higher than fixed primer | **Run and judged invalid** (3k steps): 2048 samples 0% feasible, training readings not reproducible |
| **E3** | R2 control: goal code at input **head** vs **tail**, 5k steps each | Compare "output difference when changing goal" and feasibility rate; if head significantly higher, R2's "reading input-layer layout" reproduces on self-trained small nets | **Run** (eleventh item): head changing goal output diff 26.6% higher (t=4.13), feasibility rate no difference (44.1% vs 43.0%) — direction reproduced, zero gain |

Failure fallback: if E1 cannot raise feasibility, the energy definition itself has a problem (fix the judge first); if E2 novelty does not rise,
`π`'s dimension/reward weights are not wired right, fall back to E1+random primer as control; E3 recorded regardless of result.

## 4. Why this is not a repeat of the tenth item

The first nine items all moved constraints **inside one network, one loss** (data, steps, soft conditioning, structural channels, differentiable penalties, multiple goals).
The three here are **structural outside** changes:

- P1/P3 hand "generation policy" to a second model, reward does not flow back to the product generator;
- P2 hands "feasibility" to the decoder (search/mask), completely leaving the loss;
- E3 borrows R2's conclusion on "input-layer layout" to test whether our conditioning code position itself is dragging;
- R6 explains: SWD is a likelihood-type term, its gradient naturally overwhelms posterior/energy terms — explaining negative result #4's "energy rising instead".

## 5. Unproven column

- `π` (16-dim process code) **injection works** (E2 verified: samples with/without primer differ sample by sample), but
  "whether µ can carry a feasible direction" not yet verified — in E2 training had noisy 11.7% feasible, π=µ evaluation 0%.
- The "novelty" metric is not fixed yet: nearest-neighbor distance to training set / within-group pairwise Chamfer / perceptual distance would significantly change conclusions.
- Masked decoding originally guaranteed only "connected to start", which erases correct but isolated goal blocks (fifteenth item); goal
  connection added now, structural completion rate 100% — but that is a **guarantee, not capability**.
- Native reach rate (no mask): `patch_swd` 53.9%, `patch_adv` 0%; and varies sharply with goal
  (goal=32 only 0.8%) — "conditioning is read" ≠ "gets it right" (fifteenth item).
- Endpoint term `--traj-weight 10` is a negative result: reach rate 53.9% → 24.6%, paths collapse to 1 (fifteenth item).
- Untested: reach rate after teacher-trajectory regression (paired supervision).
- Only 2D 8×8; 3D point clouds, rotation-invariant energy untouched.
- R4 has no formal paper, R5's repo and numbers unverified locally (`api.github.com` judged a local address, fetch refused);
  citing them can only be "clues", not proven conclusions.
- E2 judged invalid (3000 steps, `crates/qat/src/primer.rs`): 2048 samples 0% feasible, training readings not reproducible under evaluation
  caliber. Note it inherited `patch_adv`, and that loss itself makes feasibility rate always 0 (eleventh item).
- E1 run: masked decoding raised feasibility from 0% to 100%, diversity 4 → 31; but 31 is still far below the 64 goals,
  "diversity supported by primer" not yet verified.
- E3 run: conditioning code at head makes "output difference when changing goal" 26.6% higher (t=4.13), feasibility unchanged (44.1% vs
  43.0%) — input-layer layout affects how much conditioning is read, not product quality.
  Readings see [`CRAM-3D-DRIFT-RESULTS.md`](CRAM-3D-DRIFT-RESULTS.md) tenth, eleventh items.