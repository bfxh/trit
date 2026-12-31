# Complete YARA semantics implementation package (spec + task cards)

> Status: **spec + task cards; full implementation in `feat/yara-expr` (PR #484)** (2026-11-14). 00–04 in this directory are the
> externally provided original spec text; `05-TASKS.md` is a set of dispatchable task cards organized per
> `docs/AGENT-TASK-STANDARD.md`. **Do not dispatch implementation cards until the P0 infrastructure is in place.**

## 1. What this is

Upgrades trit-re's YARA subset from "scalar properties + hand-written recursive descent" to a **complete frontend + pe object model
for official YARA 4.5.4 semantics**:

- New frontend `crates/trit-re/src/yaraparse/y2/`: lexer, rule skeleton, strings,
  condition expressions (arithmetic/comparison/string operators/of/for/module paths).
- New pe model `crates/trit-re/src/sigscan/pe2/`: builds an object tree from raw bytes,
  covering headers/section table/overlay/Rich/imports/exports/resources/version info.
- Acceptance: replay of the **2732 official vectors** in `tests/data/yara_expr/*.tsv`,
  **wrong verdicts must be 0**, abstentions may only decrease.

Spec files:

| File | Contents |
|---|---|
| `00-RULES.md` | Seven red lines, working method, budget ledger, gates |
| `01-SEMANTICS.md` | Official semantics (three states, arithmetic, floats, strings, of/for, module objects) |
| `02-FRONTEND.md` | Lexer, rule skeleton, strings, condition parsing, file split |
| `03-PE-MODEL.md` | pe object model (pseudo-code + field table + readings) |
| `04-CODE-MAP.md` | Code map after the seam patch, verified/to-write list |
| `05-TASKS.md` | Task cards (T00–T32) and dependency order |

## 2. Current state check (2026-11-14)

Neither `origin/main` (`0f833b3d`) nor the starting point `e0f37d8` in the repo contains the following files;
the "seam stage" described in the spec does not exist:

| Thing referenced in the spec | Current repo state |
|---|---|
| `ref/0001-seam.patch` (seam patch) | **Not provided**; the seam has been implemented from scratch per `02/03/04` (see below) |
| `tests/data/yara_expr/*.tsv` + `fixtures/` | **Partly committed**: 83 reproducible minimal cases (`tools/gen_vectors.py` generates them; not the full 2732) |
| `tests/yara_expr_vectors.rs` (replay harness) | **Committed** (minimal-set replay) |
| `tools/gen_vectors.py` | **Committed**; `check_vectors.py` / `cite.py` / `gen_value_probes.py` still missing |
| `tasks/` (original task cards) | **Missing** (`05-TASKS.md` in this directory is the organized version) |
| `crates/trit-re/src/yaraparse/y2.rs` | **Placeholder committed** (`Err`) |
| Seam modules `sigscan/pe2.rs`, `xscan.rs`, `xeval.rs` etc. | **Implemented from scratch**; `pe2::build/call` is still a placeholder |

⇒ **Red line 3 (wrong verdicts must be 0) cannot be enforced right now**: no vectors means no acceptance. Per
red line 1 of `00-RULES.md`, one also cannot just "read the spec and guess semantics" and force-write it.

### Full implementation (delivery package, 2026-11-14)

- Branch **`feat/yara-expr`** (PR **#484**): 52 files / 10384 lines / **277 tests**;
  spec in repo `docs/YARA-EXPR.md`, tests in `crates/trit-re/tests/yara_expr*.rs`
  and `tests/fixtures/yara_expr_rules.yar`.
- Delivery package readings: `yara_diff.py` 178 rules × 92 real PE files = **DIFF 0**;
  `yara_expr_probe.py` **631** expected mismatches 0; `yara_pe_walk.py`
  OK 53803 / ABSTAIN 689 / DIFF 0 (92 samples not packaged; recompute command in
  `docs/YARA-EXPR.md` section 6).
- This directory keeps only the spec and task cards; the earlier minimal-set/seam rewrite **has been reverted** (not adopted).

## 3. Execution order

```
P0 infrastructure (blocking, must be done first)
  T00 Apply seam patch + baseline check
  T01 Vector set / fixtures / replay harness / tools
  T02 Budget ledger and task cards landed
      ↓
P1 Frontend (parallel with P2)
  T10 lex.rs → T11 file.rs → T12 strings.rs
  T13 cx.rs → T14 cx_arith.rs → T15 cx_atom.rs → T16 cx_of/cx_for/cx_ident.rs
  T17 Wire parse_rules_v2 in
      ↓
P2 pe model (parallel with P1)
  T20 Header/directories/section table/overlay → T21 Rich → T22 Imports
  T23 Exports → T24 Resources/version info → T25 Rest + gap table
      ↓
P3 Wrap-up
  T30 Switch over the old frontend → T31 Docs/CHANGELOG → T32 Full gates + real-sample cross-check
```

**Parallelism constraint**: T10–T17 and T20–T25 are independent (the frontend only depends on `sigscan::expr`
nodes, pe only depends on `modreg::Node`), so the two lines can proceed at once; T30 must wait for both to
finish, and is a separate PR.

## 4. Acceptance chain (run for every card)

```bash
cargo fmt --all -- --check
cargo clippy -p trit-re --all-targets --locked -- -D warnings
cargo test -p trit-re --locked
cargo test -p trit-re --test yara_expr_vectors -- --nocapture
git checkout e0f37d8 -- scripts/module_budget_baseline.json
python -I scripts/module_budget.py --update
python -I scripts/module_budget.py
python -I scripts/hazard_gate.py
python -I scripts/secret_scan.py
python -I scripts/docs_hygiene.py
python -I scripts/test_surface.py
```

Replay prints three numbers: **agree / abstain / wrong verdict**. `错判 != 0` forbids committing;
for each card, set `GAP_CEILING` in `tests/yara_expr_vectors.rs` to this round's abstention count
(decrease only).

Seam-stage baseline (spec `04-CODE-MAP.md` §5):

| Vector file | Agree | Abstain | Wrong verdict |
|---|---:|---:|---:|
| `expr_core.tsv`（1408） | 334 | 1074 | 0 |
| `rule_level.tsv`（72） | 35 | 37 | 0 |
| `pe_fields.tsv`（1252） | 0 | 1252 | 0 |
| **Total (2732)** | **369** | **2363** | **0** |

## 5. Effort and feasibility assessment

| Stage | Cards | Equivalent (agent) | Notes |
|---|---:|---:|---|
| P0 infrastructure | 3 | 1–2 days | Depends on external patch/vectors; if vectors must be generated, needs a `yara-python 4.5.4` environment |
| P1 Frontend | 8 | 4–6 days | Mostly lexing/parsing, `01-SEMANTICS` covers it fully |
| P2 pe model | 6 | 6–9 days | **Heaviest**: 1252 per-field vectors; resources/version info is deep water |
| P3 Wrap-up | 3 | 2–3 days | T30 deletes the old frontend, largest blast radius, must be a separate PR |
| **Total** | **20** | **about 15 agent-days** | With the two implementation lines in parallel, roughly 2–3 weeks wall-clock |

**Feasibility judgment**:

- The spec is high quality: every semantic carries a vector ID / official source basis, and the three-state discipline matches the existing
  "never collapse `Unknown`" principle; suitable for agents to execute.
- **The biggest blocker is not code, it's the acceptance assets**: the patch, 2732 vectors, replay harness
  are not in the repo. Without them tasks can only be written as "implement then cross-check", while the red lines and gates
  all require 0 wrong verdicts per PR.
- The budget ledger is tight: old files have 0 headroom (`sigscan.rs` 280/280, `eval.rs` 213/213,
  `rule.rs` 87/89, `scan.rs` 43/101, `yaraparse.rs` 285/286); all new logic
  must go into new files, and new files target ≤400 lines.
- T30 deletes the old frontend and edits `main.rs`/`yaraparse.rs`; it's the only card allowed to change old assertions,
  and must be reviewed separately.

## 6. Recommendations

1. **Fill in P0 first**: commit `ref/0001-seam.patch`, `tests/data/yara_expr/`,
   and `tools/check_vectors.py` (or authorize generating with `yara-python 4.5.4`
   and freezing). Without this step none of the later cards meets "reproducible acceptance".
2. After P0, run T10–T17 and T20–T25 as two parallel lines; one PR per card, no blocking each other.
3. Wait for both lines to merge before T30, as a separate PR, listing the replaced old assertions and
   corresponding vector IDs in the description.
4. Any "not in the spec, not covered by vectors" case: abstain per red line 1 and register it, don't guess.

## 7. Relationship to other main-repo docs

- High-level task card: `docs/AGENT-TASKS/S-YARA-FULL.md` (S-level four hard thresholds).
- Task package standard: `docs/AGENT-TASK-STANDARD.md`.
- Existing YARA subset readings: `docs/SECURITY-RE.md` N4 lines, `docs/CALIBRATION.md`.