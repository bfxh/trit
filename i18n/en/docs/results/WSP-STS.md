# Edit-set gate on real sentence vectors (STS-style pair decisions)

## Why this layer was added

`editset_gate` takes single-token rows of `word_embeddings` as input — real, but not sentence vectors.
With `torch` / `transformers` installed, a local all-MiniLM-L6-v2 can encode actual sentences,
closing part of this unproven gap.

## Protocol

| Role | Definition |
|---|---|
| Input | 384-dimensional sentence vectors encoded by `transformers` (`encode_sts.py` generates pairs JSON) |
| Teacher | full-precision sentence vectors with `cos(a, b) >= threshold` |
| Student | absmean ternarized sentence vectors → ternary `query` layer → cosine of the two 384-dimensional outputs |
| edit set | pairs the student currently gets wrong (editing must fix them) |
| keep set | pairs the student currently gets right (editing must leave them unchanged) |

Difference from `editset_gate`: the decision is **the cosine of two sentence vectors**, no longer relying on a single row of the `query` layer as the readout;
however, the student is still a single `query` layer, not an end-to-end model.

### Generate pairs

```bash
# isolated venv to avoid polluting global Python
python -m venv $TMPDIR/sts-venv
$TMPDIR/sts-venv/Scripts/python.exe -m pip install torch transformers
$TMPDIR/sts-venv/Scripts/python.exe encode_sts.py   # writes $TMPDIR/sts-pairs.json
```

`encode_sts.py` uses 16 handwritten sentences (8 paraphrase groups + cross-topic controls), takes all `i<j` combinations,
for 120 pairs in total; sentence vectors use mean pooling + L2 normalization.

### Run the gate

```bash
cargo run --release -p trit-wspace --example editset_sts -- \
  --pairs sts-pairs.json --safetensors model.safetensors \
  --tuned tuned.safetensors --threshold 0.5
```

## Real readings

all-MiniLM-L6-v2, 16 sentences / 120 pairs, `--tuned` = synthetic Δ (10,128 trits):

| threshold | teacher positives | baseline right/wrong | edit_fixed after patch | keep_broken after patch | right/wrong after patch |
|---|---:|---|---:|---:|---|
| 0.3 | 8 | 120 / 0 | 0 | 0 | 120 / 0 |
| 0.5 | 8 | 118 / 2 | 0 | 0 | 118 / 2 |
| 0.8 | 5 | 115 / 5 | 0 | 0 | 115 / 5 |

How to read it:

1. **The ternary student is near saturation on the handwritten sentence set** (115–120 / 120 correct), and the edit set has only 0–5 samples —
   this sentence set is too easy; ternarization + a single `query` layer already separates paraphrases;
2. The synthetic Δ **fixes 0 and breaks 0** at every threshold: changing 10,128 trits did not flip any of the 120 pair decisions —
   unlike `editset_gate` (word-vector row input, 24/64 broken), cosine on sentence-vector input is insensitive to these coordinates;
3. The two numbers say **the same thing**: under the current protocol, edits can neither change nor break decisions; what is missing is a "harder task".

### Harder pairs (85 pairs: fine-grained / negation / long sentences)

The 16-sentence paraphrase set is too easy (115–120 of 120 correct, edit set only 0–5). Switching to
the 85 pairs of `scripts/encode_sts_pairs.py` (134 sentences, 25 positive / 60 negative, human labels:
fine-grained differences + negation + long-sentence paraphrases + cross-topic):

| threshold | baseline right/wrong | edit set | edit_fixed after patch | keep_broken after patch |
|---|---:|---:|---:|---:|
| 0.3 | 40 / 45 | 45 | 1 | 0 |
| 0.5 | 47 / 38 | 38 | 6 | 0 |
| 0.8 | 59 / 26 | 26 | 1 | 0 |

How to read it:

1. **The edit set grows from 0–5 to 26–45** (38 at 0.5), so the gate finally has statistical meaning;
2. The ternary student gets only 47–59 / 85 on fine-grained/negation pairs: a single-layer ternary `query` cannot distinguish
   "mat vs sofa", "is vs is not", or "kick vs catch";
3. The synthetic Δ (10,128 trits) at threshold 0.5 **fixes 6 / 38 (15.8%) and breaks 0 / 47** —
   unlike the previous "fix 0, break 0", once the task is harder, edits begin to have a measurable marginal effect, still at zero cost.

## Unproven column

- Sentences are still handwritten templates (134 sentences, 85 pairs), not the STS benchmark; fine-grained/negation pair coverage is limited (25 positive / 60 negative);
- the student is still a single ternary `query` layer with no attention / pooling / multiple layers; not end-to-end STS;
- `--tuned` is a synthetic Δ (flip every 10th element), not real HF fine-tuning;
- the ternary student is near saturation on the paraphrase set, but only 55% correct on fine-grained/negation pairs — this is already covered by the 85-pair readings;
  what is really missing is a real annotated dataset, not more handwritten sentences;
- `--keep`/`--edit` `certify` certificates were not run (pair decisions are not a single output, so Oracle does not apply),
  and only the two numbers edit_fixed / keep_broken are reported.

## Interfaces

- `examples/editset_sts.rs`: read pairs JSON, construct teacher/student decisions, and run delta-patch before/after statistics;
- `encode_sts.py` (session temp directory, not checked in): reference implementation for generating pairs JSON with a local model.