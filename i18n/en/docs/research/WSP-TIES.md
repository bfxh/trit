# `task-merge --trim`: TIES trimming step (P1)

## Gap

TIES-Merging (arXiv 2306.01708) has three steps: **trim** → **elect sign** → **disjoint merge**.
This repo already has the latter two (weighted vote + sign synthesis); the first is missing: at every coordinate, all tasks' votes enter the vote.
The `MergeReport.dropped` field has always been 0, reserved for this step.

## Trim in ternary space

In f32, trim is "keep the top-k% largest |Δ|", with continuous magnitude. In ternary weights a vote's magnitude has only three tiers:

| |Δ| = |target − base| | Meaning |
|---|---|
| 2 | Sign flip (`-`↔`+`) |
| 1 | Swap with 0 |
| 0 | Target equals base (no edit produced, never enters the vote) |

So trim degenerates in ternary to **trimming by tier**: keep sign-flip votes first, then ±0 swap votes.

```rust
pub struct TrimOptions {
    pub top: Option<TrimTop>, // Count(n) 或 Fraction(ratio)
    pub margin: f64,          // |Σ wᵢ·Δᵢ| < margin 的坐标整条丢弃
}
```

- `TrimTop::Count(n)`: keep the n votes with largest |Δ| per coordinate; ties broken by weight descending, then task order (stable).
- `TrimTop::Fraction(ratio)`: keep `ceil(ratio × 票数)` votes per coordinate, at least 1 vote.
- `margin`: if the trimmed vote sum's absolute value is below the threshold, keep base and count the coordinate in `dropped`.

`TrimOptions::default()` is bit-for-bit identical to `merge_tasks_weighted_report` (guarded by tests).

## Usage

```bash
# 每坐标只让 |Δ| 最大的一票说话（TIES k=1 的三值特例）
trit-wspace task-merge base.wsp a.wsp b.wsp c.wsp --trim 1

# 保留 40% 的票（每坐标向上取整，至少 1 票）
trit-wspace task-merge base.wsp a.wsp b.wsp c.wsp --trim 0.4

# 票差不足 1.5 的坐标整条丢弃
trit-wspace task-merge base.wsp a.wsp b.wsp c.wsp --trim-margin 1.5

# 两者可叠加，但见下面的警告
trit-wspace task-merge base.wsp a.wsp b.wsp c.wsp --trim 1 --trim-margin 1.5
```

`--trim` and `--dare-rate/--dare-per-task` are mutually exclusive: DARE has its own `dropped` semantics; enabling both paths at once mixes two kinds of "dropping" into one field.

## Real readings

### MiniLM `query` 384×384 (first 80 rows × 300 cols, 24,000 edits per task for three tasks)

| Scenario | voted | ties | changed | dropped |
|---|---:|---:|---:|---:|
| no trim | 24,000 | 2,543 | 21,457 | 0 |
| `--trim 1` | 24,000 | 0 | 24,000 | 0 |
| `--trim-margin 1.5` | 24,000 | 0 | 13,429 | 10,571 |
| `--trim 1 --trim-margin 1.5` | 24,000 | 0 | 0 | 24,000 |
| `--trim 0.4` | 24,000 | 0 | 24,000 | 0 |

Measured three merge results (no trim / trim 1 / margin 1.5) with `certify --keep-samples 64`: all **64/64 regressed**.
A synthetic change of 24k trits is itself enough to destroy 384-dim behavior; trim only decides "which votes merge", not this floor.

### XOR (2-2-1, oracle 4 samples)

Three tasks: A changes one cell to `0` (|Δ|=1), B changes the same cell to `+` (|Δ|=2), C changes another cell.

| Scenario | changed | dropped | before_loss | after_loss | exact |
|---|---:|---:|---:|---:|---|
| no trim | 2 | 0 | 0 | 3 | false |
| `--trim 1` | 2 | 0 | 0 | 3 | false |
| `--trim-margin 2` | 0 | 2 | 0 | 0 | **true** |

Two usable conclusions:

1. **margin is the conservative knob**: the threshold drops low-agreement coordinates entirely, directly restoring base's correct behavior on XOR;
2. **count-trim does not improve correctness**: it only changes "which vote wins"; on this example the result equals no trim.
   To make trim improve metrics you need "votes with the right direction but different magnitudes at the same coordinate", which the synthetic task lacks.

## Warning: stacking order

`--trim 1 --trim-margin 1.5` drops **all** 24,000 coordinates (changed=0).
Cause: count-trim first compresses each coordinate to one vote, so the vote sum is only ±1/±2, and `margin 1.5` trims almost everything.
The two knobs' thresholds must be calibrated against the "post-trim" vote sum; use only one when conservative behavior is needed.

## Unproven section

- No real multi-task HF fine-tuning (synthetic tasks are 24,000 deterministic edits per task); trim's benefit on real task arithmetic untested;
- In ternary space trim only sees three |Δ| tiers, far coarser than f32's top-k%, not fully corresponding to TIES's original "magnitude";
- The margin threshold depends on task count and weight scale; no adaptive default;
- Interaction with `--tune-weights` untested (joint weight tuning + trim search not done).

## Interface

- `TrimTop` / `TrimOptions` (`keep()`, `is_identity()`);
- `merge_tasks_weighted_trim(base, tasks, weights, trim)`;
- `merge_tasks_weighted_trim_report(...) -> (Net, MergeReport)`;
- CLI `task-merge --trim K|ratio [--trim-margin M]`, outputs `trim_top{kind,value}` and `trim_margin`.