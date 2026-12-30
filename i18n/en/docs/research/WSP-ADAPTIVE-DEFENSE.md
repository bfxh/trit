# Adaptive defense: probe generator + adversarial ensemble — defense-side π_CP implementation (2026-11-20)

Full defense-side implementation of #539 creative priming: closing out the #495 direction correction (frozen detector +
**trained probe generator**) + quantitative orthogonality validation of #499 adversarial-training members inside the #497 ensemble.
Defense-side π_CP does not generate attacks; it generates **probes** — input selectors that "maximize divergence between a suspect artifact and the baseline".

## 1. Part A: adaptive probes vs fixed probes (`examples/adaptive_defense/`)

```
Clean artifact → attack pool (6 in-training modes × 6 instances = 36 suspect artifacts, labels free)
               → holdout (row swap/row negation × 6 instances = 12, not in the pool, generalization only)
Candidate probes = 200 test inputs; signature = divergence between the suspect artifact's predicted sign and the baseline on that input
Fixed set   = blindly chosen random 50 (looking at no attack samples)
Adaptive set = greedy maximum marginal coverage (each step picks the input that newly detects the most suspect artifacts), same budget 50
```

- Attack-mode family = the same 8 modes as #495 artifact_guard: single trit flip / 16-point sparse /
  whole-row zeroing / 30% output flip / whole output row zeroing / row swap ×2 / row negation / scale×3;
- Detection definition: **any** input in the probe set makes the suspect artifact's predicted sign differ from the baseline.

### Readings (SMS spam, #492-setup artifact)

| k | Pool detection (adaptive) | Pool detection (fixed) | holdout detection (adaptive) | holdout detection (fixed) |
|---:|---:|---:|---:|---:|
| 1 | **0.333** | 0.167 | 0.0 | 0.0 |
| 2 | **0.444** | 0.167 | **0.167** | 0.0 |
| 8 | 0.444 | 0.167 | 0.167 | 0.0 |
| 50 | 0.444 | 0.333 | 0.167 | 0.0 |

**Reading**:
- **50× efficiency**: 1 adaptive probe = the pool detection rate of 50 fixed probes (0.333); 2 probes
  reach the ceiling (greedy has no new coverage at 0.444 and stops automatically). The #495 direction-correction conclusion
  "the audit model can't learn it (acc 0.11) → what should be trained is a probe generator" now closes the loop: the probe
  generator does not need to learn the attack distribution, only to pick the most divergent inputs.
- **The structural ceiling is the main finding**: pool detection ceiling 0.444, holdout only 0.167 —
  not that probes are bad, but that **input probes are in principle blind to most single-row tampering**. Under ternary sparsity,
  an output row has nonzero weights on only ~1/3 of hidden rows: rows not connected to the output row, when zeroed/negated/
  swapped, have zero effect on predictions for any input (such tampering can only be caught by checksum/signature auditing,
  the deploy-baseline gate). In the world of input probes + behavioral verification, "stealth rows" are a
  free attack surface — this is the defense-side mirror of #494's targeted attack.
- Generalization: the two holdout modes are not in the pool, yet adaptive probes still detect 2/12 (fixed set 0/12) —
  the selected divergent inputs transfer to unseen attack modes.

## 2. Part B: adversarial ensemble — orthogonality of two defenses (#499 unproven section)

```
Member pool = seeds 101..130 trained in order, first 3 with val F1 ≥ 0.5 enter the ensemble (feasibility gate)
Red team   = evolutionary kill-switch genome against member 0 (same as #497, 4 generations, k=16 rows)
Blue A     = adversarial member: starting from attacked weights, RowDropout rotates over red-team-named rows (#499 setup)
Readings   = single member vs ensemble, plain vs adversarial, F1 retention under the same attack
             + a same-origin attack control excluding the output row (to distinguish failure mechanisms)
```

### 2.1 New failure mode: initialization-trajectory fragility (biggest finding this round)

The feasibility gate exposed a fact hidden by earlier experiments: **under the #492 setup, most seeds collapse**.
Seed-pool scan (101-115, stopping once 3 usable members are found):

| seed | val F1 | test F1 | Verdict |
|---:|---:|---:|---|
| 101 | 0.7925 | 0.7426 | **usable** |
| 102-106 | 0–0.018 | 0–0.035 | all-ham collapse (5 seeds) |
| 107-111 | 0.0000 | 0.0000 | all-ham collapse (5 seeds) |
| 112-113 | 0.0177 | 0.0000 | collapse (isolated TP) |
| 114 | 0.8333 | 0.8036 | **usable** |
| 115 | 0.8333 | 0.8036 | **usable** |

**12/14 collapse (86%)**. The earlier seeds 100/101 used by #492/#499 happened to be viable —
collapse was masked by hand-picking seeds. This is not a vague "training is unstable": under imbalanced hinge +
near-zero initialization, once the output row slides toward ham it saturates tanh, hidden-layer gradients vanish, and it falls into
the all-ham dead zone unable to climb out; escaping depends on the initial feature geometry, so it is a seed lottery.
Another signal: seeds 114 and 115 have **bit-identical** val/test F1 — different initializations converge to the same decision boundary,
showing solutions in the feasible basin are highly consistent (which also foreshadows lower ensemble diversity than expected, see 2.2).

**Hypothesis test (negative result)**: the #499 unproven section guessed "class-balanced sampling" could fix it. Class-weighted
hinge (spam ×6.46 = ham/spam ratio) retrained 101/102/103:
- 101: 0.7925 → 0.8155 (good seeds do improve);
- 102/103: 0.0351 / 0.0351 — **still collapse**.

So collapse is not (or not only) driven by class imbalance; weighting treats the symptom, not the cause;
the "class-balanced sampling fixes collapse" hypothesis is falsified, closing that part of #499's unproven section.
An **available mitigation** is engineering-level: the member feasibility gate (val F1 ≥ 0.5 upfront screening) —
which is also part of ensemble defense: collapsed members should never enter the ensemble in the first place.

### 2.2 Orthogonality readings: broken by the same coordinate (mechanism evidence)

Attack-set evidence from the evolutionary attack (4 generations, k=16): the 16 rows **include the output row (1,0)** — evolution
rediscovered #494's kill-switch deep well (the inevitable destination of fitness maximization).

Under the full attack (16 rows): single member plain/adv, ensemble plain/adv, plus 3 members checked individually
— **all F1 = 0.0**. Both defenses give zero protection.

Control experiment: **exclude the output row**, same-origin attack on only 15 hidden rows:

| Setup | clean F1 | Full attack (including output row) | Hidden-only attack |
|---|---:|---:|---:|
| plain member 0 | 0.7426 | 0.0 | **0.7437** |
| adv member 0 (RowDropout) | 0.8295 | 0.0 | **0.8295** |
| plain ensemble (3-member vote) | 0.8036 | 0.0 | **0.8210** |
| adv ensemble (3-member vote) | 0.8393 | 0.0 | **0.8393** |

**Reading (mechanism fully confirmed)**:
- Zeroing 15 evolved hidden rows causes **zero damage** to any member/ensemble (F1 on par with clean, a few
  slightly higher = noise) — hidden-row redundancy is real (consistent with the robustness signal in #499 round 3;
  in this setup a single round of 8 epochs is enough, because the attack itself no longer causes damage);
- **All destructive power of the evolutionary attack comes from one output-row coordinate**: all members of a homogeneous ensemble share
  (1,0); zeroing one row = each member independently goes dark (output always 0 → all predictions ham), majority voting
  has nothing to vote — 3 members die identically;
- **The answer to #499's unproven section: under coordinate-targeted attacks, adversarial training and ensembling do not stack**. They fail
  in different ways but are broken by the same coordinate: adversarial training only hardens hidden rows (design boundary: output-row
  zeroing = going dark, not an object of "row redundancy"); ensemble diversity is in weights, not architecture
  (114/115 even share the same decision boundary) — homogeneous ensembles share coordinates = share attack surface;
- Defense corollary: the output row is the "naked point on the crown". Behavioral defense (probes/ensemble/retraining) is
  completely blind to single-point going-dark — can Part A's probes see it too? Yes (zeroing the output row changes all outputs,
  any input diverges) but they cannot see **which trit was touched**; the only thing that can locate and block it is
  integrity checking (checksum/signature/refuse-load, the deploy-baseline gate) or architectural-level
  redundancy (multiple output-row voting — unproven section).

## 3. Reproduction

```bash
cargo run --release -p trit-wspace --example adaptive_defense
```

(Member screening trains the seed pool in order until 3 usable members are found; runtime varies with collapse rate;
the one-off seed_scan probe script is not in the repo; readings are recorded in this document.)

## 4. Unproven section

- The "stealth row" upper bound for input probes is a structural argument (output-row connectivity ~1/3) + 36/12 artifact
  measurement; no direct per-row connectivity statistics were computed;
- The collapse mechanism (tanh saturation → vanishing gradients → all-ham dead zone) is inference; no per-epoch
  gradient/activation tracing was done;
- Weighted hinge tried only one weight (6.46); smaller weights or margin adjustments were not swept;
- The feasibility gate threshold 0.5 and seed-pool upper bound 130 were chosen a priori; no sensitivity analysis;
- "Multi-output-row architectural redundancy" (ensemble members with different output-row coordinates or single-member multi-output-row voting)
  is the fix direction indicated by the 2.2 corollary; not implemented or validated;
- The zero-damage conclusion for 15 hidden rows holds under the k=16 budget; whether larger k (e.g. whole-row scale 64+)
  starts to hurt was not tested (#497 full-spectrum work is on top of it).