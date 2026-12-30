# `repair` route attempt: fixing known erroneous samples (negative result)

## Goal

Previous editing goals all pushed weights toward tuned (`--tuned` + `delta::diff_weights`). This step changes the goal to
**fixing known erroneous samples**: the edit set contains samples the student misclassifies, `repair` searches for an **exact minimal patch** in discrete space,
and `certify_nets` then checks whether the keep set was damaged.

## Attempt

`examples/editset_repair.rs` (unmerged): the task is the same as `editset_gate` (`word_embeddings` rows as input,
f32 `query` layer as teacher, ternary `query` + ternary readout layer as student), with the edit source changed to:

```rust
repair(&student, &edit, &RepairOptions { max_edits: 1, beam_width: 1, .. })
```

## Result: infeasible

| Budget | Result |
|---|---|
| `edit-limit 4 --max-edits 1 --beam-width 4` | Did not finish in over 2 minutes |
| `edit-limit 1 --max-edits 1 --beam-width 1` | `memory allocation of 147456 bytes failed` |

`147456 = 384×384`: the beam search in `repair` clones the whole network for each candidate (147k trits), which is infeasible in both memory and time
at 384×384 (or two layers of 1536×384 + 384×1536).

## Alternative reading: `localize` candidate upper bound (merged PR #465)

`editset_bound` uses `localize` two-level localization to reduce candidates to 8 rows × 32 trits = 132, then performs single-point/double-point verification
(with keep checks). Actual readings:

| Item | Value |
|---|---:|
| Baseline edit_loss / keep_loss | 8 / 0 |
| Best single point | `row 262 col 3 → 0`: edit_loss 8→7, keep_loss 0 |
| Double point | 276 pairs, none better than single point |
| Reachable within candidate space | **false** |
| keep damage rate | 0 |

## Conclusions

1. **The real beam search in `repair` is infeasible at 384×384** (memory/time); the `repair` route can only fall back to
   the `localize` candidate upper bound;
2. Among the 132 candidates, one cell fixes at most 1/8, and two cells cannot fix the second error — **repairing known erroneous samples is unreachable within this
   candidate space**;
3. So "changing the edit target" currently cannot produce stronger readings than "pushing weights"; to truly repair erroneous samples, we need
   - a smaller network (reduce candidate scale), or
   - a candidate-restriction interface for `repair` (search only load-bearing rows/specified trits), or
   - a different edit primitive (such as whole-row/whole-block replacement).

## Candidate restriction interface (scope)

`RepairOptions` adds `scope: Option<Vec<Edit>>`:

- `None`: exhaustive over all weights (original behavior);
- `Some(候选)`: beam search selects only from the given candidates; radius 1 / radius 2 / BFS paths all go through `scoped_candidates`.

CLI:

```bash
# 只允许改 layer 0 的第 0 行（该行所有 trit + bias，各 2 个目标值）
trit-wspace repair broken.wsp --oracle keep.json --rows 0:0 --max-edits 1

# 只允许改指定的单个 trit（layer:row:col:to）
trit-wspace repair broken.wsp --oracle keep.json --trits 0:0:0:-
```

`--rows` and `--trits` are mutually exclusive; if there is no solution within scope, it returns `found: false` (no out-of-scope edits).

End-to-end verification (XOR 2-2-1, one cell damaged):

| Command | Result |
|---|---|
| `--rows 0:0 --max-edits 1` | `found: true`, 1 edit, only changes `layer 0 row 0 col 0` |
| `--trits 0:0:0:-` | `found: true`, 1 edit |
| `--trits 1:0:0:+` (no solution) | `found: false` |

Tests: 3 in `tests/repair_scope.rs` (scoped only changes allowed coordinates, scope with no solution returns None, unscoped still repairs).

## `localize` row selection + scoped repair readings

`editset_repair_readout` (new example): `localize` selects load-bearing rows on the edit set → expands to candidates →
`repair` runs beam search with `scope` → `certify_nets` checks edit/keep.

| edit set | max_edits | beam_width | candidates | found | Time |
|---|---|---|---|---|---|
| 8 | 2 | 16 | 6,160 | **false** | 1m49s |
| 2 | 2 | 8 | 6,160 | **false** | 22.7s |
| 1 | 2 | 8 | 6,160 | **false** | 18.6s |

How to read:

1. Even when the edit set shrinks to a **single sample**, it remains unreachable within 2 points in load-bearing rows;
2. Consistent with the #465 candidate upper bound (single point fixes at most 1/8, double point shows no improvement);
3. So "repairing known erroneous samples" is **infeasible within 8 load-bearing rows × 2 points — it is not a budget problem**.

## Row-level primitives (`--row-ops`)

`RepairOptions.row_ops: bool`: adds `NegateRow` (negate the whole row) and adjacent `SwapRows` to candidates;
with `scope`, they are added only for rows covered by scope (not all 384 rows of the network).

Readings (`editset_repair_readout`, 8 edit / 64 keep, 8 load-bearing rows):

| Configuration | candidates | found | edits | edit after_loss | keep regressed | Time |
|---|---|---|---|---|---|---|
| No row-ops (#479) | 6,160 | false | — | — | — | 22.7s |
| `--row-ops` | 6,160 + 16 | **true** | 2 | 0 | **64** | 7.8s |

How to read:

1. Row-level primitives make it **reachable** within 2 points: 2 edits found in 7.8 seconds, fully fixing the edit set;
2. But the keep set is **64/64 completely damaged** — the cost of fixing edit is collapse of overall behavior;
3. This is exactly what `certify_nets` catches: `certified=false` (keep regressed 64).

## keep constraint (`--keep`)

`RepairOptions.keep: Option<Oracle>`: when given, accepts only patches where "edit all correct **and** keep all correct";
`energy` adds 10 × keep mismatch count as a soft penalty to steer the search away from damaging keep.
CLI `repair --keep <oracle|->`.

Readings (8 edit / 64 keep, 8 load-bearing rows, `--max-edits 2`):

| Configuration | found | edit after_loss | keep regressed | Time |
|---|---|---|---|---|
| No row-ops (#479) | false | — | — | 22.7s |
| `--row-ops` (#481) | true | 0 | 64 | 7.8s |
| `--row-ops --keep` (this round) | **false** | — | — | 1m37s |

How to read:

1. Without the keep constraint, `repair` finds a "fix edit" solution, but keep is completely destroyed;
2. Adding the keep constraint, **no solution that "fixes and does not damage keep" can be found** in the same candidate space;
3. This shows that within these 8 load-bearing rows and 2 points, repair and preservation fundamentally conflict — it is not a search budget problem.

## Unproven section

- The candidate restriction interface is implemented (scope + `--rows`/`--trits`), but full readings with `localize` row selection on 384×384 have not been run;
- Nothing beyond single-point/double-point (3+ points) was searched;
- The candidate space is limited to 8 rows × 32 trits and does not represent global unreachability;
- The task is still `word_embeddings` input + f32 teacher, not STS pairs.