# Edit-set gate on the real STS benchmark

## Data

The `test` split of `mteb/stsbenchmark-sts` (1,379 rows, official human similarity 0–5). Binarization follows the official convention:

- `score >= 4` → positive
- `score <= 2` → negative
- `score == 3` → dropped (neutral pair)

Take the first 400 pairs (132 positive / 268 negative, 507 neutral pairs dropped) and encode sentence vectors with the local all-MiniLM-L6-v2.
The protocol is identical to `editset_sts`: teacher = human labels, student = ternarized sentence vectors → ternary `query` layer → cosine of the two 384-dimensional outputs, threshold decision.

```bash
# isolated venv (torch / transformers / datasets)
HF_ENDPOINT=https://hf-mirror.com python scripts/encode_sts_bench.py \
  --model <本地 MiniLM 快照> --out sts-bench.json --limit 400
cargo run --release -p trit-wspace --example editset_sts -- \
  --pairs sts-bench.json --safetensors model.safetensors \
  --tuned tuned.safetensors --threshold 0.5
```

> Downloading the dataset directly from `huggingface.co` reports `missing the 'X-Repo-Commit' header` (the proxy returns an empty body);
> only `HF_ENDPOINT=https://hf-mirror.com` can fetch the files.

## Real readings

400 pairs, `--tuned` = synthetic Δ (10,128 trits):

| threshold | baseline right/wrong | edit set | edit_fixed after patch | keep_broken after patch | right/wrong after patch |
|---|---:|---:|---:|---:|---|
| 0.3 | 369 / 31 | 31 | 0 | 0 | 369 / 31 |
| 0.5 | 372 / 28 | 28 | 0 | **4** | 368 / 32 |
| 0.8 | 270 / 130 | 130 | 3 | 0 | 273 / 127 |

How to read it:

1. **At low thresholds the ternary student is already 92%–93% correct** (369–372 / 400), with an edit set of only 28–31;
   raising the threshold to 0.8 drops it to 67.5% (270 / 400) and grows the edit set to 130 — the threshold is the most sensitive knob of this gate;
2. **Keep damage appears for the first time**: at threshold 0.5 the synthetic Δ breaks 4 previously correct pairs (`keep_broken=4`),
   whereas previous handwritten sentence sets were all 0 — this is the first measurable "editing has a cost" on a real benchmark;
3. Fixing ability is still weak: `edit_fixed` only appears at threshold 0.8 with 3 fixes (2.3% of 130).

## Comparison with handwritten sets

| Dataset | Pairs | Ternary student accuracy | edit set | edit_fixed | keep_broken |
|---|---:|---|---:|---:|---:|
| Handwritten paraphrase | 120 | 96%–100% | 0–5 | 0 | 0 |
| Handwritten fine-grained/negation (85 pairs) | 85 | 55%–69% | 26–45 | 1–6 | 0 |
| STS benchmark (400 pairs) | 400 | 67.5%–93% | 28–130 | 0–3 | 0–4 |

The real benchmark sits between the two: harder than paraphrases, easier than the fine-grained handwritten set; it is the first dataset
where `keep_broken` is non-zero.

## Unproven column

- Only the first 400 pairs were used (the benchmark has 1,379 rows), not the full test set;
- the binarization thresholds (4 / 2) are the official convention, and 507 neutral pairs were dropped;
- `--tuned` is still a synthetic Δ (flip every 10th element), not real HF fine-tuning; `edit_fixed` only says "this kind of edit is weak"
  and cannot be extrapolated to real fine-tuning;
- the student is still a single-layer ternary `query`, not end-to-end STS; sentence vectors come from the full-precision MiniLM forward pass, with only the `query` layer compressed;
- no multi-seed / multi-subset runs, and the sampling order of the 400 pairs was not randomized.

## Interfaces

- `scripts/encode_sts_bench.py`: build pairs JSON from `mteb/stsbenchmark-sts` (official score binarization);
- `examples/editset_sts.rs`: read pairs JSON, construct teacher/student decisions, and run delta-patch before/after statistics.