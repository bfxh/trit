# External math corpus evaluation integration (external, pinned commit)

This directory integrates an **external preprint corpus** (address not stored; provided via `SOURCE_URL` env var at fetch time) as an
external evaluation corpus, without making it a dependency:

- Not in the Cargo/Lake workspace, no Mathlib introduced; `interop/lean` remains a 4.37.1 project without Mathlib.
- The external corpus's Lean library is pinned to **Lean 4.34.1 + Mathlib + 30 SHA-pinned dependencies**; the two Lake projects are not mixed.
- Evaluation has two layers, with evidence grades stated separately:
  1. **Catalogue audit (A, measured)**: read-only over the pinned commit's `lean/formalization.yaml`, `lakefile.lean`, and comparator configs; checks whether files/modules/theorem names/dependency pins are self-consistent.
  2. **Comparator dynamic verification (not measured, scripts only)**: needs Linux + `comparator` + `landrun` + `lean4export` and building the Mathlib dependencies before it can run; not in CI, not claimed to pass.

## Pinned snapshot

| Item | Value |
|---|---|
| Source | External preprint directory (address not stored; see `SOURCE_URL`) |
| Commit | `4eaee87548250b2682affda7d05d947c05554bae` |
| Catalogue version | `formalization.yaml` v0.4 |
| Lean | `leanprover/lean4:v4.34.1` |
| Dependencies | 30 git requirements all pinned to 40-char SHA; Mathlib `d13f23b` |
| Observation date | 2026-11-08 |

## Audit baseline (A)

The baseline from running [`audit.py`](audit.py) is in [`results/2026-11-08-4eaee87.json`](results/2026-11-08-4eaee87.json):

- `sources` **176**, `main_results` **208**, unique comparator configs **192** (one config can carry multiple theorems, up to 6).
- Comparator directory: **419** `.json`, **678** `.lean`; of which **227** `.json` are not referenced by `status.main_results`.
- All 208 main results satisfy: catalogue file exists, comparator config exists and parses, `declaration` is in `theorem_names`, `solution_module`/`challenge_module` corresponding `.lean` files exist.
- `permitted_axioms` are all `{propext, Quot.sound, Classical.choice}`; `enable_nanoda`: false 199, true 3, default 6 (counted by comparator config).
- The audit does **not** prove these theorems are accepted by the Lean kernel, nor that the comparator passes; dynamic verification has not been run.

### Caveats

- The external corpus README's "300 / 719 top-line results ~42%" is **second-hand (B)**; `formalization.yaml`'s `status.main_results` has only 208 entries; the two cannot substitute for each other and the audit does not force alignment.
- The comparator directory's 419 configs are not 419 main results: only 192 are referenced by the current catalogue; the rest may be supporting results, old configs, or entries not yet hooked into the catalogue.
- This repo's `interop/lean` 738 ternary conformance entries and the external corpus's math formalization are two independent evaluations, not merged in counting.

## Running

```sh
# 1) 稀疏拉取固定提交（不含 Mathlib/OAI blob 主体）；地址由环境变量提供，不入库
SOURCE_URL=... interop/lean/openai_math/fetch_sparse.sh /tmp/ext-math

# 2) 结构审计（stdlib only；失败返回非 0）
python3 interop/lean/openai_math/audit.py \
  --repo /tmp/ext-math \
  --json /tmp/ext-math-audit.json
```

Manual Comparator (Linux, needs a full checkout, not run in CI):

```sh
interop/lean/openai_math/run_comparator.sh \
  --repo /path/to/ext-math \
  --out /tmp/comparator.json \
  ComparatorChallenges/QuasiRiemannHypothesis.json
```

- Prerequisites: `comparator`, `landrun`, `lean4export` on `PATH`; install per the upstream corpus comparator README.
- The script checks the commit and toolchain, then runs `lake update`, `lake exe cache get`, `lake env comparator <challenge>`.
- This is manual verification of a **trusted corpus**, without extra `systemd-run` isolation; do not feed untrusted solutions to it.
- The external corpus is pinned to 4.34.1; although Lean 4.35 merged comparator into core (`lake comparator`), this integration does not force upgrading the corpus.

## CI

The `external-math-audit` workflow is manual `workflow_dispatch` only, running sparse fetch + audit; Comparator dynamic verification is not in CI (cost and landrun dependency don't suit the default lane).

## Evidence boundaries

| Claim | Grade |
|---|---|
| Pinned commit catalogue counts and structural self-consistency | A (measured by this repo's script) |
| README's 300/719 coverage | B (upstream statement, not recomputed) |
| Comparator/kernel actually passing | Not run (scripts prepared; cannot count as a result) |