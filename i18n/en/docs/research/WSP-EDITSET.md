# Edit-set gate: "edit achievement rate / keep-set damage rate" on real 384-dim inputs

## Why this layer

`certify` already has edit/keep dual-set semantics, but previously only verified on XOR: the MiniLM `query` layer has no companion task,
so the certificate can only prove "behavior unchanged", not "the edit was learned correctly". This layer adds the **real numbers** on the edit side.

## Why not STS retrieval pairs

The original plan used STS text pairs for a "sentence-vector similarity" task, but local `torch` import failed
(`ModuleNotFoundError: No module named 'torch._utils'`), so `transformers` could not run MiniLM forward,
and no real sentence vectors were available. Switched to **existing real tensors** from the same model; the protocol needs no tokenizer or forward:

| Role | How it is taken |
|---|---|
| Input | Random rows of `embeddings.word_embeddings.weight` (384-dim real word vectors), absmean-ternarized |
| Teacher | f32 `query` layer × original f32 input, then dot with f32 readout vector r and take the sign |
| Student | Ternary `query` layer + ternary readout layer (1×384), outputs a 1-dim ternary label |
| edit set | Samples where student and teacher disagree (edits must fix them) |
| keep set | Samples the student already gets right (edits must leave them unchanged) |

The readout vector r is row `--readout-row` of the f32 `query` layer—real model weights, reproducible;
changing the row number changes the readout direction, used to check the conclusion is not a single-point coincidence.

## Usage

```bash
cargo run --release -p trit-wspace --example editset_gate -- \
  --safetensors model.safetensors --tuned tuned.safetensors \
  --samples 512 --edit-limit 8 --keep-limit 64 --readout-row 0
```

- `--tuned`: give the same tensor after f32 fine-tuning; runs `delta::diff_weights` to generate a ternary patch (only `query` layer),
  then `certify_nets` judges both edit achievement and keep preservation; omit to report baseline only.
- `--edit-limit` / `--keep-limit`: edit/keep set sizes; `--samples`: max labeled samples to take.
- `--out`: write report to disk (JSON).

## Real readings

all-MiniLM-L6-v2, `query` 384×384, `word_embeddings` 30522×384, `--samples 512`, seed 7;
`--tuned` uses synthetic Δ (flip every 10th element, 10,128 trits changed in ternary).

| readout-row | Labeled | Disagreements | edit before→after | fixed | keep damage | certified |
|---|---:|---:|---|---:|---:|---|
| 0 | 108 | 44 | 8 → 5 | 3 | 24 / 64 | false |
| 1 | 92 | 28 | 8 → 5 | 3 | 20 / 64 | false |
| 5 | 108 | 44 | 8 → 3 | 5 | 20 / 64 | false |
| 0 (zero-edit control) | 108 | 44 | 8 → 8 | 0 | 0 / 64 | false |

How to read:

1. **Edit achievement rate 37.5%–62.5%** (3–5 / 8), while **keep-set damage rate 31%–37.5%** (20–24 / 64)—
   with the same 10,128-trit edit, fixing one edit sample costs 4–8 keep samples on average;
2. Zero-edit control: with `changed=0` neither edit nor keep moves, yet the certificate is still `false` (edit not achieved)—
   the gate's edit side is not always true, and the keep side does not count "no change" as damage;
3. All three readout groups agree in direction (few fixed, many damaged), not a single-point coincidence.

## Unproven section

- The readout vector is one row of the `query` layer, not a real STS/retrieval head; task semantic strength is weaker than sentence-vector similarity;
- Inputs are **single-token word vectors**, not sentence vectors; no tokenization, attention, or pooling;
- `--tuned` is synthetic Δ (flip every 10th element), not real HF fine-tuning; the conclusion only says "this kind of edit can't pass the bar",
  not an inference about real fine-tuning's edit achievement rate;
- Ternary student and f32 teacher have different readout precision (ternary readout layer vs f32 dot product); disagreements include readout quantization error;
- Did not run `repair`'s exact minimal patch (384×384 beam search is too heavy); the "how much can be achieved" upper bound is unmeasured.

## Interface

- `examples/editset_gate.rs`: the sole implementation of this page's protocol, outputs `baseline` / `delta` two JSON sections;
- Reuses `delta::diff_weights`, `certify_nets` (`KeepReport`'s `fixed` field is exactly the "edit achieved" count).