# `certify`: keep-set side-effect certificate (P0-2)

## Problem

Model edits in continuous weight space (ROME / MEMIT / AlphaEdit) have no reproducible equality check: after editing you can only compare
relative logit drift, "did we break anything on the preservation set" always speaks in tolerances, and reports cannot be
reviewed entry by entry by a third party.

Ternary weights turn edits into **bit-by-bit replacement**, so the same thing can be written as a certificate: run the keep set before and after the edit,
compare each sample's ternary output, using `==` rather than an error threshold.

## Verdict

An edit holds only if two things hold simultaneously:

- **Keep set**: samples unrelated to this edit (input + expected output) must still be correct sample by sample;
- **Edit set** (optional): samples this edit must achieve must all be correct.

Per-sample five-way classification, only one class is a violation:

| Verdict | Before | After | Violation |
|---|---|---|---|
| `preserved` | right | right | no |
| `fixed` | wrong | right | no (shouldn't happen in keep set; counted separately) |
| `regressed` | right | wrong | **yes** |
| `drifted` | wrong | wrong, output changed | no |
| `stale` | wrong | wrong, output bit-identical | no |

The certificate also records facts about the patch itself: `noop` (target already equals current), `repeated` (same position written multiple times),
`touched`. They don't change behavior but inflate the "how many bits edited" reading.

## Usage

```bash
# 补丁 + 保持集（带标签的 oracle）
trit-wspace certify base.wsp --patch patch.json --keep keep.json \
  --edit edit.json --certificate certificate.json --out edited.wsp --strict

# 直接比两个工件（外部量化器产出的 edited.wsp）
trit-wspace certify base.wsp --edited edited.wsp --keep keep.json

# 从网络自身行为采样保持集：证明"行为一字未变"，不需要外部标签
trit-wspace certify base.wsp --patch patch.json --keep-samples 256 --seed 7
```

- `--keep-samples N [--seed S]`: random ternary inputs + current output as expected (`certify::behavior_set`),
  works for wide inputs too (`Oracle::sampled_behavior` is bounded by the 2^20 enumeration domain; this is not);
- `--strict`: non-zero exit when the certificate fails (for CI gates);
- `--allow N`: allow N violations (default 0);
- `--certificate <path>`: write certificate JSON, schema `trit-wspace.certificate.v1`.

## Real readings

all-MiniLM-L6-v2 `encoder.layer.0.attention.self.query.weight` (384×384, 147,840 trits)
imported as WSP1; keep set via `--keep-samples` (random ternary inputs + current output), `--seed 7`.

| Scenario | Samples | preserved | regressed | certified | patch facts |
|---|---:|---:|---:|---|---|
| `delta-patch.json` (2026 trits, synthetic Δ + trim 0.2) | 64 | 0 | 64 | false | edits 2026, touched 2026 |
| `delta-edited.wsp` (same edit, compare artifacts directly) | 64 | 0 | 64 | false | — |
| `delta-edited.wsp` (seed=11) | 256 | 0 | 256 | false | — |
| No-op single point (`to` equals current) | 64 | 64 | 0 | true | noop 1 |
| All 384 rows `set_scale 2.0` | 64 | 64 | 0 | true | scales 384, touched 0 |
| Truly change one cell (row 5 col 7: `0`→`+`) | 64 | 62 | 2 | false | touched 1 |

How to read:

1. The synthetic Δ only changes 2,026 trits (1.4%), yet changes 64/64 samples' ternary outputs—on such weights,
   "small edit" and "behavior unchanged" are unrelated; any edit report without keep-set verification is untrustworthy;
2. A single-point change hits only 2/64: a random keep set is insensitive to **small** edits. Catching small edits requires a real-task
   keep set, otherwise the certificate says "pass" with insufficient coverage—a clear boundary of this scheme;
3. `set_scale` changes 384 rows, `touched=0`, 0 violations: the certificate distinguishes "changing f32 readings" from "changing behavior",
   exactly the direct manifestation of ternary gauge freedom (positive scale doesn't change behavior).

## Unproven section

- MiniLM `query` layer has no companion task; the keep set above is a **behavior snapshot**, not a real NLP keep set;
  out-of-distribution inputs are outside the certificate;
- No real task oracle covering the 384-dim output; the "is the edit set achieved" gate hasn't run on real weights yet;
- The certificate only answers "didn't break on this keep set", not "did the edit learn the target behavior"—that needs an edit set;
- `noop`/`repeated` cover `set_trit`/`set_bias`/`set_scale`/`swap_rows` (including two bit-identical rows)/
  `negate_row`/`set_tile`/`fill_tile`; `tests/certify_facts.rs` cross-checks 60 random patches with the brute-force criterion "is the network bit-identical after apply".
  `swap_rows`'s write coordinates still don't participate in `repeated` (the union of two swapped rows has no
  "repeatedly write the same target" semantics).

## Interface

- `certify::certify_nets(base, edited, keep, edit, options)`: compare two artifacts directly;
- `certify::certify(base, patch, keep, edit, options)`: apply patch then produce certificate;
- `certify::apply_and_certify(...) -> (Certificate, Net)`: for CLI disk output;
- `certify::patch_facts(base, patch)`: no-op/repeated target statistics;
- `certify::behavior_set(net, samples, seed)`: behavior-snapshot keep set from random ternary inputs;
- `Verdict` / `SampleRow` / `KeepReport` / `PatchFacts` / `Certificate` (all `to_json`).