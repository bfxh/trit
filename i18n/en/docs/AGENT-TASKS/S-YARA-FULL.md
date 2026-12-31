# S-tier task: full YARA semantics (expression language + module objects + official differential + property tests)

> Level **S** (3–10 days equivalent); can run 2–3 sub-lines in parallel; starting branch in §1.
> Detailed spec and dispatchable task cards: `docs/YARA-EXPR/` (`00`–`05`). This file is the high-level acceptance card.
> This is not "patch up the grammar a bit": the criteria are **official-engine differential + three-valued property tests + performance budget**
> all three holding simultaneously.

## 1. Starting point

- Repo: `bfxh/trit`; branch: `feat/pe-sections` (contains PR #457 prerequisite work).
- Environment: Rust 1.89+; `yara-python 4.5.4` (`uv` or pip); N1 four-quadrant sample directory.
- Baseline: `cargo test -p trit-re` = 194 passing (subject to measurement at the starting SHA).

## 2. Required reading

- `docs/security/SECURITY-RE.md` N4 row (historical official differential conclusions and semantic divergences).
- `docs/reference/CALIBRATION.md` §3 (comparison harness and probe method).
- `crates/trit-re/src/yaraparse/{cond,cond_cmp,cond_leaf,cond_tail,rulebuild}.rs`
- `crates/trit-re/src/sigscan/{eval,resolve,strval,pepaths,sections,rich,regex}.rs`

## 3. Goals (each testable)

### G1 Arithmetic/bitwise expressions
`+ - * / % & | ^ << >> ~`, unary `-`, parentheses, official precedence; division by zero / invalid shift
parsed as `Unsupported`. Criterion: synthetic expression matrix × official output agree entry by entry.

### G2 Variables and range iteration
`for any|all|N i in (lo..hi) : ( body )`, including nesting and scopes; endpoint semantics pinned by
official probes. Criterion: ≥40 rules × official differential DIFF 0.

### G3 Dynamic array indexing
`pe.sections[i].name` (`i` a variable/arithmetic); out of bounds = definitely undefined → false;
missing context = abstain. Criterion: boundary samples (0 / n-1 / n / n+1) asserted entry by entry.

### G4 String functions
`contains` / `icontains` / `startswith` / `istartswith` / `endswith` /
`iendswith` / `matches`; empty strings, case, non-UTF-8 bytes settled by official probes.

### G5 pe module objects
`pe.imports` / `pe.exports` / `pe.resources` / `pe.version_info`'s
`number_of_*` + indexed fields; fields outside the subset remain named abstentions.

### G6 Three-valued property tests (hard gate)
Add `tests/yara_props.rs` (or equivalent):
- `Unknown` participating in any new operator/function does not fold to `False`;
- Kleene laws (commutativity/associativity/absorption/De Morgan) hold at the evaluation layer;
- Monotonicity: as evidence increases `False → True/Unknown`, never backwards;
- Random rules × random samples 10k verdict pairs, no panic, no hang.

### G7 Scale differential (hard gate)
≥200 rules × N1 four quadrants ≥50 real samples: **DIFF 0**; every
`SUBSET-GAP` has a registered reason entry by entry (document table).

### G8 Performance budget
New syntax degrades scan throughput on the existing rule set by ≤10% (same machine, same sample batch,
median of at least 5 runs); `SCAN_BUDGET` behavior does not regress.

## 4. Non-goals

- Do not implement `math` / `hash` / `dotnet` / `elf` modules (unless required by G5 verification).
- No YARA-X compatibility; do not run samples (purely static).
- Do not relax any existing three-valued criterion.

## 5. Acceptance

```bash
cargo test -p trit-re
cargo clippy -p trit-re --all-targets --locked -- -D warnings
cargo fmt --all -- --check
python -I scripts/module_budget.py
python -I scripts/hazard_gate.py
python -I scripts/secret_scan.py
python -I scripts/docs_hygiene.py
python -I scripts/yara_diff.py --trit <exe> --rules <rules-v3.yar> --samples <N1>
```

Expected: DIFF 0; test count ≥ baseline + new; all gates exit code 0.

## 6. Off-limits

- Do not push `main`; do not modify `module_budget_baseline.json` line limits (only
  `--update` to register new files/tighten).
- Do not delete or weaken existing `Unsupported`/`Unknown` paths.
- Do not extend "officially undefined" syntax into a superset.

## 7. Failure modes

- Semantics undecidable → write official probes first (dual candidates/boundary samples), do not guess.
- Performance budget missed → record baseline, degradation magnitude, cause, enter as a negative result.
- Syntax rejected by the official engine → reject identically at the parse layer, whole rule `Unsupported`.

## 8. Deliverables

- Code + unit/integration/property tests.
- `docs/YARA-EXPR/01-SEMANTICS.md`: semantics, three-valued propagation table, known divergences; directory index in `docs/YARA-EXPR/README.md`.
- CHANGELOG / SECURITY-RE N4 / CALIBRATION synced.
- PR description includes: test count, DIFF/SUBSET-GAP counts, throughput baseline comparison.

## 9. Self-check

See `docs/AGENT-TASK-STANDARD.md` §6; additionally: G6 property tests must pass under both
`cargo test -p trit-re --release` and debug builds.