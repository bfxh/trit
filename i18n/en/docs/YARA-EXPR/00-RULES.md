# 00 Red lines and working method

> Read this whole file before starting. It takes precedence over any task card: if a task card conflicts with this file, this file wins and you stop and report.

---

## 1. Seven red lines

1. **Don't guess.** Semantics found in neither docs nor vectors make it abstain: evaluation gives `Unknown` (`Expr::Abstain(原因)` or not putting the field into the pe tree), parsing gives `Unsupported` (`Err(原因)`). Abstaining is always safe; guessing wrong is not.
2. **`Unknown` must not become false.** It only disappears when "the other side has already decided the result" (`false and 未知`, `true or 未知`). Anywhere `Unknown => false`, `unwrap_or(false)`, `unwrap_or(0)` or similar appears, stop and look again.
3. **Wrong verdicts must be 0.** `tests/yara_expr_vectors.rs` prints three numbers: agree, abstain, wrong verdict. As long as wrong verdicts aren't 0, do not commit.
4. **Don't change vectors, don't change samples.** Things under `tests/data/yara_expr/` are readings from the official engine. If vectors and your code disagree, the code is wrong.
5. **Don't raise the budget ledger.** See section 3.
6. **Don't delete tests, don't weaken assertions.** There is only one case for changing an existing assertion: the few listed in `tasks/T30` (official readings contradict old assertions); when changing, write the corresponding vector ID in the commit message.
7. **Don't push `main`, don't touch shared worktrees, don't execute any sample.**

## 2. How to do each task card

```
1. Read the task card and the spec sections it points to.
2. First write the unit tests the card asks for (they will fail).
3. Write the implementation until the unit tests pass.
4. Run the vector replay and look at three numbers:
     cargo test -p trit-re --test yara_expr_vectors -- --nocapture
   Wrong verdicts must be 0. Lower GAP_CEILING in tests/yara_expr_vectors.rs to this run's printed abstention count.
5. Run the full gate set (section 4).
6. Commit. One commit per card.
```

The ceiling in step 4 **may only be lowered**. If this round's abstention count is higher than the ceiling, you broke something that used to compute.

## 3. Budget ledger (the easiest place to get stuck)

Every `.rs` file in the repo has a line cap equal to its line count when registered. `scripts/module_budget.py` checks "every file ≤ its own cap", with a single-file hard cap of 800 lines.

**Existing files** (present in the starting commit `e0f37d8`): caps are fixed and all sit flush at the cap, with 0 headroom. To add a line, first remove a line.

**New files**: can be re-registered before this branch merges. Before every commit, always run these two:

```bash
git checkout e0f37d8 -- scripts/module_budget_baseline.json
python -I scripts/module_budget.py --update
```

The first restores the ledger to the starting state; the second registers all new files at their current line counts and tightens old files that shrank. This way new files can grow within the branch, while old files never exceed their starting caps.

When `--update` reports `REFUSED … GREW`:

| Situation | What to do |
|---|---|
| It reports an old file | You made it longer. Move the extra logic into a new file, or merge a few comment lines to make room. **Don't hand-edit JSON** |
| It reports a new file over 800 lines | Split it into two files |

The seam patch has already handled the old files that need touching; current line counts and caps:

| File | Lines | Cap |
|---|---|---|
| `sigscan.rs` | 280 | 280 |
| `sigscan/eval.rs` | 213 | 213 |
| `sigscan/rule.rs` | 87 | 89 |
| `sigscan/scan.rs` | 43 | 101 |
| `yaraparse.rs` | 285 | 286 |

After this there is only one more place that touches old files: the `T30` switch (the old frontend file is deleted entirely, `yaraparse.rs` and `main.rs` only shrink or stay flat; the card gives line-by-line changes). Before that, **don't touch any old file**.

Leave yourself room when writing new files: **target ≤400 lines per new file**.

## 4. Gates

Run them all before every commit; commit only when all pass:

```bash
cargo fmt --all -- --check
cargo clippy -p trit-re --all-targets --locked -- -D warnings
cargo test -p trit-re --locked
git checkout e0f37d8 -- scripts/module_budget_baseline.json
python -I scripts/module_budget.py --update
python -I scripts/module_budget.py
python -I scripts/hazard_gate.py
python -I scripts/secret_scan.py
python -I scripts/docs_hygiene.py
python -I scripts/test_surface.py
```

Common failures:

| Symptom | Cause and fix |
|---|---|
| clippy reports `dead_code` | You wrote a function not used yet. Either wire it in, or don't write it in this card. The seam patch has three annotated `#[allow(dead_code)]`; the card says when to remove them |
| clippy reports `too_many_arguments` | Collect parameters into a struct. If it truly can't be split, add `#[allow(clippy::too_many_arguments)]` (there is precedent in the repo) |
| `test_surface` reports "test without assertion" | Every `#[test]` needs at least one `assert` |
| `hazard_gate` alarms | You used `unsafe`, `transmute`, `static mut` or similar. This task doesn't need them; delete them |
| `fmt --check` fails | Run `cargo fmt --all` |

## 5. Code conventions

- Product code must not use `unwrap()`, `expect()`, `panic!`, or direct indexing `a[i]` (when `i` comes from input). Use `get`, `?`, `let … else`. Test code is free to.
- Integer arithmetic: values from input always use `checked_*` or `wrapping_*`, whichever the spec says.
- Comments and docs are in Chinese, writing "why", not "what". When citing official behavior, include the vector ID.
- Error reasons (`Err(String)`) clearly state which grammar rule got stuck, including the offending token. These reasons appear verbatim in the CLI's `UNSUPPORTED` line.
- `CHANGELOG.md` is only appended after `## [Unreleased]`, without changing adjacent entries. It is written all at once in the last doc card; earlier cards don't touch it.

## 6. What to do when stuck

| Situation | What to do |
|---|---|
| A vector keeps being a "wrong verdict" | Use `python3 tools/cite.py find '<条件>'` to find similar vectors, and compare with the matching subsection of `01-SEMANTICS.md`. Still unclear: make this kind of expression abstain (parse-time `Err`), and state in the commit message which IDs therefore abstain |
| Two statements in the spec contradict | Vectors win. No vector covers it → abstain, and report |
| Old files can't free up lines no matter what | Stop and report; don't raise the ledger |
| Some pe field mismatches on some sample | See `03-PE-MODEL.md` section 10: in that case don't put the field into the tree |
| Need a new public interface the spec doesn't mention | Stop and report |

"Report" means: write in the commit message or PR description where you got stuck, what you tried, what the current state is. Don't cover it up with a guess that looks like it works.

## 7. Glossary

| Term | Meaning |
|---|---|
| Undef | Official undefined, definitely has no value |
| Unknown | Missing evidence, trit's abstention |
| Unsupported | This rule can't be parsed or official compilation fails, with a reason; gives no verdict when scanning |
| Abstain / gap | This side gives Unknown or Unsupported while official gives a verdict. Not an error, but the reason must be registered |
| Wrong verdict | This side gives the opposite verdict from official, or official fails to compile while this side gives hit / no hit |
| Vector | One row in `tests/data/yara_expr/*.tsv`, a frozen official reading |
| Seam | `ref/0001-seam.patch`: the starting point where the old and new frontends coexist |