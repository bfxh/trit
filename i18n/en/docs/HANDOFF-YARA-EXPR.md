# HANDOFF: YARA expression language and module object model (super hard)

> For the engineer/model taking over: this is an **independently verifiable** high-difficulty task. Starting branch
> `feat/pe-sections` (GitHub `bfxh/trit`); prior work pushed the YARA subset to
> "scalar attributes + array style + rich_signature + private + string equality". This task upgrades
> it to a **complete expression language + module object model**; acceptance is **DIFF 0** against official
> `yara-python 4.5.4` hit sets.

## 0. What to read first (in order)

1. The N4 row of `docs/SECURITY-RE.md` — current subset boundary and official diff conclusions over time.
2. The "official YARA cross-check" section of `docs/CALIBRATION.md` — harness and probe method.
3. Code starting points:
   - Parsing: `crates/trit-re/src/yaraparse/{cond,cond_cmp,cond_leaf,cond_tail,rulebuild}.rs`
   - Evaluation: `crates/trit-re/src/sigscan/{eval,resolve,strval,pepaths,sections,rich}.rs`
   - Three-valued types: `resolve::Resolved` (numeric), `strval::StrResolved` (string),
     `trit_core::value::Ternary` (rule verdict).

## 1. Goals (all mandatory)

### A. Arithmetic and bitwise expressions
`+ - * / % & | ^ << >> ~`, unary `-`, parentheses, official precedence; division by zero/illegal shift =
compile error (same type as official, parse layer `Unsupported`, no silent abstention).

### B. Variables and range iteration
```yara
for any i in (0..pe.number_of_sections - 1) : (
    pe.sections[i].name == ".text"
)
for all i in (1..N) : ( uint8(i) != 0 )
```
Loop variable scoping, nesting, `0..N` endpoint semantics (inclusive/exclusive) follow official probes.

### C. Dynamic array indexing
`pe.sections[i].name` (`i` = variable/arithmetic expression); out of bounds = **definite undefined**
→ comparison false (following existing three-valued discipline); missing context = abstain.

### D. String functions
`contains` / `icontains` / `startswith` / `istartswith` / `endswith` /
`iendswith` / `matches`. Only string operands allowed; `matches` reuses the existing Pike VM.
Each function's empty-string/case/non-UTF-8 byte semantics pinned by official probes.

### E. Module object extension (pe)
Array-style access to `pe.imports` / `pe.exports` / `pe.resources` / `pe.version_info`
(at least `number_of_*` + indexed fields); field set follows official docs +
`yara-python` probes. Fields outside the subset continue as **named abstention** (`Unknown`), no guessing.

### F. Three-valued discipline (hard constraint)
Every new construct must define `Unknown` propagation; **unknown never folds to false**. Syntax the official compiler
rejects with the same type → whole rule `Unsupported` (with reason), no silent skip.

## 2. Non-goals

- Don't implement `math` / `hash` / `dotnet` / `elf` modules (unless needed to verify pe).
- No YARA-X compatibility.
- Don't run scanned samples (purely static).
- Don't change the meaning of existing three-valued criteria (only add evidence surfaces, never loosen).

## 3. Acceptance (reproducible)

```bash
cargo test -p trit-re
cargo clippy -p trit-re --all-targets --locked -- -D warnings
cargo fmt --all -- --check
python -I scripts/module_budget.py
python -I scripts/hazard_gate.py
python -I scripts/secret_scan.py
python -I scripts/docs_hygiene.py
python -I scripts/yara_diff.py --trit <trit-re.exe> --rules <new_rules.yar> --samples <N1 样本目录>
```

Criteria:
- Official diff **DIFF 0**; every `SUBSET-GAP` must have a registered reason in docs (not a failure,
  but must be explained item by item).
- Test count only grows, never shrinks; `module_budget` doesn't raise the ledger (make room by splitting files).
- CHANGELOG / SECURITY-RE N4 / CALIBRATION / new `docs/YARA-EXPR.md` kept in sync.

## 4. Deliverables

1. Code + unit/integration tests (incl. adversarial syntax: division by zero, overflow, nested loops, out-of-bounds indexing).
2. `docs/YARA-EXPR.md`: syntax table, precedence, three-valued propagation table, known differences from official.
3. CHANGELOG, SECURITY-RE N4, CALIBRATION updates.
4. PR description with measured readings (MATCH/DIFF/SUBSET-GAP counts + test counts).

## 5. Known traps (to save time)

- Endpoints and empty-range semantics of `for ... in (range)` (official probes run two sets of boundary samples).
- Arithmetic overflow: does official wrap at 64 bits or reject? Probe before implementing.
- `pe.sections[i]` out of bounds inside loop body = definite undefined (not Unknown).
- Behavior of string functions on `wide`/non-UTF-8 bytes; `matches` only eats the existing regex subset.
- Unknown in arithmetic: does official short-circuit first or treat the whole thing undefined? Pin operator by operator.
- The budget ratchet is tight: new logic should prefer new files (`cond_arith.rs`, `strfunc.rs` etc.),
  don't change the ledger cap.

## 6. Starting point and collaboration

```bash
git clone git@github.com:bfxh/trit.git
cd trit
git switch feat/pe-sections
```

Reference PR: #457 (`pe.sections[N]` + private + `.name` + rich_signature three latents).
When done, commit, push, open PR per project convention; don't push `main` directly.