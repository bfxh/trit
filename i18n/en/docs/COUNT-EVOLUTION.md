# Variable-order evolution × model counting: readings under same-budget random control (2026-11-14)

Putting the "forecast / learning / evolution" trio onto `trit-count`'s DPLL exact model counting:
without touching DPLL internals, only do **variable index permutation** on the input CNF (pure syntactic bijection, preserves count),
searching for a variable order that makes the search tree smaller. Readings are compared with a **same-evaluation-budget random permutation control**,
otherwise "just trying several permutations" would itself be miscredited to evolution/learning.

## 1. Mechanism (why you can change the search tree without touching DPLL)

- `count_cnf`'s `residue` compresses occurring variables at each node to `1..=m` in **old-index ascending order**;
  `choose_var` picks the branching variable by weighted occurrence count, tie-breaking with `Reverse(var)`.
- Input index permutation changes "who gets the new high compressed number", thus changing tie-breaking and residue dictionary order;
  the count itself is unchanged (variable renaming is a bijection on satisfying assignments).
- So permutation is a legal injection point that **preserves semantics, changes search trajectory**; every permutation asserts
  `count == 基线 count`, and the identity permutation also reproduces baseline `nodes`.

## 2. Protocol

- Implementation: `crates/trit-count/examples/evolved_count.rs` (716 lines).
- Four modes (`--mode`):
  - `random`: same-evaluation-budget random permutation control (ablation lower bound);
  - `evo`: elite 2 + OX1 crossover + fixed-span mutation (`n/8`);
  - `evo-adapt`: evolution + EWMA tracking generation best, stall doubles/improvement halves mutation span, cap `n/4`;
  - `full`: evolution + adaptation + QAT ternary classifier (6→32→2, `trit-learn`) pre-filtering candidates.
- Budget: `pop=10 × generations=20 = 200` evaluations of **distinct permutations** (evolution with elite cache
  actually 200–202); search seeds 7/11.
- Instances: random 3-SAT, `vars=44, clauses=187` (near phase transition ratio 4.26),
  20 instance seeds × 2 search seeds = 40 pairs; baseline nodes 41–481 (median 84).
- Learning labels: **above the median** of the currently evaluated set (relative-quality proxy); when trainset < 8 entries or
  trainset accuracy < 0.60 it **explicitly bypasses**, not pretending to filter.

## 3. Readings

### 3.1 Matching family: permutation entirely ineffective (strong negative control)

Matching family `(x0&y0)|…|(x_{n-1}&y_{n-1})` (24 pairs, dual-rail encoding):

| Item | Value |
|---|---:|
| Baseline nodes | **683** |
| Best nodes after 200 random permutations | **683** (bit-for-bit unchanged) |
| Count gate | `4^24 - 3^24 = 281192547174175`, bit-for-bit identical |
| Conclusion | Fully symmetric structure ⇒ variable renaming is search-tree isomorphism; **such instances cannot validate variable-order search** |

### 3.2 Random 3-SAT: permutation works, but gains mainly come from "trying more"

40 pairs (20 instances × search seeds 7/11), metric = baseline nodes / best nodes:

| Mode | Mean | Median | Min | Max | Runs with improvement |
|---|---:|---:|---:|---:|---:|
| `random` | 1.1678 | 1.0998 | 1.0000 | 1.6809 | 38/40 |
| `evo` | 1.1768 | 1.1013 | 1.0000 | 1.6809 | 38/40 |
| `evo-adapt` | **1.1822** | **1.1187** | 1.0000 | **1.7556** | 38/40 |
| `full` | 1.1736 | 1.1006 | 1.0000 | 1.6809 | 38/40 |

Pairwise comparison (same instance + same search seed, `best_nodes` subtracted):

| Mode vs `random` | Mean fewer nodes | Win / tie / loss |
|---|---:|---:|
| `evo` | **0.88** | 10 / 28 / 2 |
| `evo-adapt` | **1.02** | 15 / 24 / 1 |
| `full` | 0.90 | 10 / 27 / 3 |

Largest gain on single instances (best across modes):

| Instance | Baseline | Best | Ratio |
|---|---:|---:|---:|
| 19 | 79 | 45 | **1.76×** |
| 10 | 123 | 83 | 1.48× |
| 18 | 81 | 55 | 1.47× |
| 15 | 233 | 187 | 1.25× |
| 14 | 155 | 125 | 1.24× |
| 7 | 481 | 450 | 1.07× |
| 17 | 41 | 41 | 1.00 (all four modes found no improvement) |

### 3.3 Learning component: fits, but still no measurable gain

- First version 12 epochs: trainset accuracy 0.40–0.70, QAT ternary layers couldn't fit;
  raised to 80 epochs, `zero_grad` every step and a 0.60 accuracy gate: **651/1000 generations
  actually enabled** (349 bypassed for insufficient samples or accuracy), accuracy when enabled
  0.60–1.00 (mean 0.68).
- Filtering really works (40 runs accepted 8000 candidates, rejected 3012, forced 0),
  but `full` vs random control is still **−0.90 nodes (10 wins / 27 ties / 3 losses)** —
  no measurable gain.

## 4. Explanation and boundaries

- **Permutation search itself works but modestly**: 38 of 40 runs per mode improved, mean
  nodes down ~15%; but the same-budget random control takes almost all the gain, evolution/adaptation saves only ~1 more node,
  on this instance distribution not enough to justify the trio.
- **Not a complexity-class result**: DPLL worst-case complexity unchanged, P vs NP still open; readings only show
  **constant factors and instance-distribution engineering** on small instances.
- **Small instance scale**: baseline 41–481 nodes, n=44; larger scale, other instance families
  (PHP / graph coloring / industrial CNF) untested.
- **Matching family is a zero-variance control**: structural symmetry makes any permutation isomorphic, not usable as a target for variable-order search.
- The classifier only eats 6 permutation features; richer features (clause graph structure, propagation radius) untried.

## 5. Corrections along the way (useful for future experiments)

1. **Closed form was wrong**: the matching family is `4^n - 3^n` (each pair 4 Boolean assignments, complement of OR-true is
   3 non-double-true per pair), not `2^n`; aligned with `tests/crosscheck.rs`.
   Baseline assertion goes first, otherwise "wrong closed form" is misattributed to "wrong permutation implementation".
2. **Seed collapse**: `Rng::new`'s `seed | 1` collapses 6/7, 8/9 etc into the same stream,
   the first version's 20 "instances" had only 11 distinct CNFs; switched to SplitMix64 mixing then making odd.
3. **Zero variance on symmetric instances**: 200 permutations of the matching family leave nodes bit-for-bit unchanged; when designing instance families first
   confirm "variable order really affects the search tree".
4. **Learning component gate**: the QAT classifier must first fit the trainset (≥0.60) before filtering is allowed;
   otherwise "learning ineffective" is just an underfitting illusion.
5. **Gradients must be zeroed every step**: `TernaryDense::update` doesn't clear accumulated gradients, the training loop must
   `zero_grad` itself; missing it turns "per-sample SGD" into cross-sample gradient accumulation (fixed and rerun,
   conclusion unchanged: `full` mean 1.1736, still no measurable gain).
6. **Same-budget random control is mandatory**: without it, the 1.17× readings would be wrongly credited to evolution.

## 6. Reproduction

```bash
# 随机 3-SAT：四模式消融（每行一个 JSON，stage=baseline/generation/final）
cargo run --release -p trit-count --example evolved_count -- \
  --family random3sat --vars 44 --clauses 187 \
  --generations 20 --pop 10 --instance-seed 19 --seed 7 --mode evo-adapt

# 匹配族零方差对照
cargo run --release -p trit-count --example evolved_count -- \
  --family matching --pairs 24 --generations 20 --pop 10 --seed 7 --mode random
```

Reading collection: 20 instance seeds × 2 search seeds × 4 modes, 160 runs total;
all runs `count_ok=true`, cumulative ≥ 32,000 permutation counts passed the "bit-for-bit identical to baseline" gate.