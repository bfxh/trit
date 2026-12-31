# `repair` upper bound: "how few trits must change to achieve the edit set" within the candidate space

## Question

The edit achievement rate from `editset_gate` comes from synthetic Δ (10,128 trits)—it answers "can this kind of edit work",
but not "what is the **minimum** number of cells to change to achieve it". `repair` was meant to answer that, but full beam search over 384×384
(147,456 trits × 8 edit samples) is infeasible.

## Approach

First narrow candidates with `localize`'s two-level localization:

1. **Row probe** (`probe_rows_adaptive`): adaptive row-level ablation on 8 edit samples, pick top rows;
2. **In-row scan** (`localize_row`): within load-bearing rows, try replacement values per position (weight + bias);
3. Keep only the target value with max `gain` per coordinate to form the candidate set;
4. For each single candidate, run full `edit ⊕ keep` verification; if single points are insufficient, try pairs among the top 24 candidates.

```bash
cargo run --release -p trit-wspace --example editset_bound -- \
  --safetensors model.safetensors --samples 512 \
  --edit-limit 8 --keep-limit 64 --top-rows 8 --top-trits 32
```

Task definition matches `editset_gate`: real `word_embeddings` rows as input, f32 `query` layer as teacher,
ternary `query` + ternary readout layer as student.

## Real readings

all-MiniLM-L6-v2, `query` 384×384, `--samples 512`, `edit-limit 8`, `keep-limit 64`,
`row-budget 64`, `top-rows 8`, `max-trits 64`, `top-trits 32`, `pair-limit 24`:

| Item | Value |
|---|---:|
| Baseline edit_loss / keep_loss | 8 / 0 |
| Rows selected by localize | 8 |
| In-row probed positions | 512 |
| Candidates after dedup | 132 |
| Best single point | `row 262, col 3 → 0`: edit_loss 7, keep_loss 0 |
| Two-point evaluation | 276 pairs, none better than the single point |
| Reachable within candidate space | **false** |
| Single-point keep damage rate | 0 |

How to read it:

1. **Among the 132 candidates, 1 cell fixes at most 1/8; no two cells fix the 2nd**—unreachable within the candidate space;
2. Keep damage rate 0 means these single edits are too small to touch the keep set—contrasting with `editset_gate`'s
   10,128 trits fixing 3/8 while damaging 24/64: **edit magnitude and side effects grow together**;
3. The 8 rows picked by `localize` cover 512 probed positions, but only 1 single point truly has gain—
   most in-row positions have no effect on the edit set.

## Unproven section

- The candidate space is determined by `localize`'s `top-rows × top-trits` (8×32), **not a global unreachability claim**;
  raising `--top-rows` to 32 and `--top-trits` to 128 might find 2–3 point solutions, but cost rises accordingly;
- Did not run `repair`'s real beam search (`beam_width`/`max_edits` parameters), only single/double-point enumeration;
- Row probing and in-row scanning are both heuristics (noted in the `localize` docs); scoring sees at most 256 samples;
- The task is still "real word-vector input + f32 query teacher + ternary readout", not end-to-end STS.

## Interface

- `examples/editset_bound.rs`: the sole implementation of this page's protocol, outputs `localize` / `best_single` /
  `best_pair` / `reachable` etc. fields;
- Reuses `localize::localize` (two-level localization) and `Oracle::loss` (edit/keep dual-set verification).