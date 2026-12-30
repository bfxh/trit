# Test expansion: why these cells

45 crates across the repo, **3247 `#[test]`s**. This round brought four crates to the table below, all green,
with `clippy -D warnings` and `fmt --check` clean.

| crate | Before | Now | + this round |
|---|---:|---:|---:|
| `trit-orch` (orchestration kernel) | 178 | **335** (296 integration + 39 unit) | +157 |
| `trit-graph` (ternary graph) | 59 | **86** (59 + 27 integration) | +27 |
| `trit-ops` (ternary operators) | 37 | **66** (37 + 29 integration) | +29 |
| `trit-unsafe` (unsafe audit) | 15 | **41** | +26 |
| `trit-eval` (evaluation/simplification) | 19 | **46** (18 integration + 19 unit + 9 property) | +18 |
| `trit-redteam` (attacker audit) | 42 | **65** (56 unit + 9 CLI) | +23 |
| `trit-machines` (ternary machines) | 26 | **34** (30 unit + 4 CLI) | +8 |

The numbers are not the point. **Stacking duplicate cases only makes tests slower, not stronger**, so first a symbol-level inventory:
count the hit rate of each crate's `pub fn/struct/enum/const` in test text, finding cells where "the public surface has it,
the test text does not". The lowest hit rates are exactly the safety/numeric faces:

```
trit-ops      31.0%    trit-unsafe  33.3%    trit-parts   46.3%
trit-eval     50.0%    trit-train   50.0%    trit-redteam 52.5%
```

## The nine groups added (`trit-orch`)

| File | Count | Failure shape watched |
|---|---|---|
| `suite_core/budget.rs` | 12 | Over-budget/over-concurrency/over-capacity: no error, just extra spending; settled overspend is sunk cost, in-flight overspend rejected |
| `suite_core/counts.rs` | 8 | If in-flight/settled are counted into "pending/rejected", numbers are all right and meaning all wrong |
| `suite_core/ternary_matrix.rs` | 11 | **Full table**: K3 AND 9 cells, dependency gate 9 cells, four-gate admission **81 cells** (True 1 / False 65 / Unknown 15) |
| `suite_core/plan_matrix.rs` | 12 | Empty id, duplicate id, duplicate dependency, dangling reference, self-loop, two-node cycle, diamond, task count cap |
| `suite_trace/store.rs` | 16 | Schema gate, bad-line **1-based line number**, out-of-order restored by seq, same-seq conflict, four legacy-step migrations |
| `suite_coordination/route.rs` | 14 | "No Unknown without obligation": every `BlockReason` maps to that output's obligation |
| `suite_coordination/claim_edges.rs` | 17 | Prefix is not a boundary, trailing slash, expired≠released, fence monotonic, path count cap |
| `suite_coordination/receipt_matrix.rs` | 14 | Four states advancing step by step; failure freezes; idempotency-key replay does not add one more |
| `suite_effects/lifecycle.rs` | 14 | Six-state transitions: skipping a state = announcing sent but not sent; rollback after Confirmed = re-sending a successful operation |

## What the other three crates add

**`trit-eval` (new `tests/eval_semantics.rs`, 18 cases)**
The evaluation layer is the executor of "conclusions come from exhaustion", so three contracts are pinned:
**bit-parallel = point-wise evaluation** (3 variables × 27 assignments × 3 semantics × 4 operators, bit-by-bit comparison);
**truth-table row i = the assignment of `decode_assignment(i)`** (row number is the ternary code,
False=0/True=1/Unknown=2); **simplification preserves semantics** (10 expressions × 3 semantics, point-wise instead of table comparison).
Also pinned: encode/decode is a bijection over the 3^3 full domain, duplicate variables rejected, out-of-domain reports `OutOfDomain`,
unbound variables encode as `Unknown` not `False`.

**`trit-redteam` (`rail.rs` +102, `blob.rs` +106, `sidechannel.rs` +118, 23 cases total)**
Three faces from the attacker's view:
- `rail.rs`: gate-level netlist analysis **precedence** (`a | b & c` is `a | (b & c)`; reversed it reads "conditional AND" as "unconditional OR"),
  `~`/`!` synonymous, `1'b0/1'b1` literals, wrong file errors instead of giving "zero findings",
  above `MAX_SIGNALS` rejects exhaustion, lone bit-line rejected, missing `y_p/y_n` panic contract pinned.
- `blob.rs`: CRC-3 takes values only within the GF(3) alphabet, **a single trit error is caught** (6-bit payload × both directions per bit all tried),
  empty/truncated/unknown semantic byte/bad version all rejected, `nvars=40` goes through `checked_pow` rejection instead of allocating an astronomical table,
  27 non-canonical encodings' **header bytes are completely identical** (difference only in the last byte).
- `sidechannel.rs`: entropy's **hand-computed values** (single class 0, split-half 1, three classes equiprobable log2(3)),
  weight-0 bucket can only contain `unknown`, `leakage = H(类别) − H(类别|重量)` takes a difference rather than another estimate,
  leakage in JSON rounds to 3 digits (excess significant digits would suggest it is an exact physical quantity), actual cap of 6 signals 729 rows.

**`trit-machines` (`vm.rs` +169, 8 cases)**
Ternary stack machine: **three 9-cell truth tables fully exhausted** (AND/OR/XOR/NOT, 27 combinations);
stack underflow (`Not` on empty stack, `And` with one element, `Dup` on empty stack, `Jz` on empty stack) all judged **truncated** and not panic —
it runs external bytecode, a bad program should not take down the audit process;
empty-stack `Halt` reports `X` ("certainly unknown"); **truncation takes priority over "only one output"**:
all paths seen point to `T`, but unseen paths may point elsewhere; giving a conclusion then is cheating.

## Five more convention traps exposed this round

1. **Truth-table row numbers follow "variable appearance order"** (`L52`). Rewriting changes the order, so "compare `values`
   before/after simplification" would misjudge equivalent as non-equivalent. Equality can only use `equivalent` (which takes the union then aligns) or point-wise `eval`.

2. **`TriBit` has no single-point accessor** (`L51`). Single-point read is `checked_get(bit)`; `value_at` belongs to `TruthTable`.

3. **CRC-3's "zero remainder" is written as trit `-1`** (`L53`). digit↔trit is `digit = value + 1`,
   so a "0 is 0" implementation turns red on half of the per-trit comparisons.

4. **`Jz` pops the stack** (`L55`). After a known conditional branch `Halt` only sees the remaining stack, empty stack gives `X` —
   this is not an interpreter bug, but "certainly unknown".

5. **In ternary, neither excluded middle nor contradiction holds**. `a | !a`, `a & !a` are both `X` when `a = X`,
   so `fold_constants` almost always returns `None` for expressions containing variables — its actual scope is narrow,
   while `a | 1 → 1` is a **local rewrite** of the absorption law, unrelated to this switch.

## Cost

**`trit-graph` (new `tests/graph_props.rs`, 27 cases)**
The dense bitset graph and sparse CSR are two storages of the same semantics, most prone to divergence. Assertions align them item by item:
nodes/key bits/out-degree/ternary counts/every edge/topological order **point-wise equal**. Also pinned:
`set_edge(…, None)` clears pos/neg bits together (clearing only the valid bit would make the next Unknown read as True),
`roots()` is forest semantics (unreachable nodes also count as roots, cannot be used as a reachable set),
a key node's negative vote is a strong veto, PageRank's mass conservation and sink self-loop,
`normalized(_,0,0)` is 0 not NaN.

**`trit-ops` (new `tests/ops_numeric.rs`, 29 cases)**
All the value of ternary arithmetic is "multiplication disappears but the result is unchanged", so every fast path must give **the same number** as the scalar reference:
`Rail` length 0..=130 full round-trip, length-2 81-pair dot-product exhaustion, "4-group AND+popcount" has no hidden cells,
`Trytes` position encoding = `2·3^k`, `TernaryMatrix` three kernels compared against scalar,
tryte whole-table/split-table/mapping three paths compared against each other (mapping just saves `%9`/`/9`, results bit-identical),
quantization rel_err hand-recomputed, degenerate inputs for four scale types.

**`trit-unsafe` (`scan.rs` +316 lines, `lexer.rs` +107 lines)**
This crate has no lib, assertions can only be inline. It tests **the scanner itself**:
`unsafe_fn` is not a keyword (underscore cannot be a separator), high-risk call window is the last 3 lines,
`SAFETY` counts as an explanation only in comments (not in strings),
`tests/benches/examples` paths listed separately and not counted in strict,
the five-tuple convention of `counts`, `collect_rust_files` skips `target/.git/node_modules/.qoder` and the file cap,
`scan_tree` groups by crate and composes K3,
non-UTF-8 `.rs` reports "read failure" rather than silently skipping.
Lexer group separate: comments/raw strings/escaped quotes/nested block comments/unclosed strings, all assert "line count unchanged".

## Three real problems exposed

1. **`claim::covers` trailing slash cannot lock subpaths** (real defect, fixed, mechanism at `crates/trit-orch/src/claim/core.rs:349`; ledger `L50`)
   `path.as_bytes().get(scope.len()) == Some(&b'/')` indexes wrong when `scope` has a trailing slash.
   Consequence: a host writing `crates/a/` can open **two non-conflicting locks** on the same directory.

2. **`Phase::Settled`'s `admission` is `Unknown` not `False`** (not a defect, but easy to misread)
   State-class reasons go through `reasons`, not `admission`; reading `admission` mistakes it for "awaiting proof".

3. **`may_retry` ≠ "can it be sent"** (semantic trap)
   `Prepared`'s `may_retry` is `false` (prepare again reports in-flight), yet it is exactly the only state allowed to truly initiate.

A few more implementation conventions are frozen (not bugs, but easy to read backwards):
`fence` is monotonically forward (giving a larger value is allowed), `ReceiptLedger::record` on a duplicate idempotency key returns idempotently instead of erroring,
`ternary_weights`'s `seed|1` merges odd/even seeds, `trit-unsafe`'s `crate_label` maps out-of-tree paths to `root`.

## Cost

- `trit-orch` is still **a single test binary** (`tests/kernel/main.rs`), full run 1.9s, incremental `--no-run` 0.22s.
- The three new integration files are each one binary: `graph_props` 0.00s, `ops_numeric` 0.00s, `trit-unsafe` merged into an existing bin.
  They only link in the corresponding crate's test targets, not changing `trit-orch`'s incremental cost.

## Reproduce

```bash
cd <repo-root>
cargo test -p trit-orch                                  # 296 + 39
cargo test -p trit-graph -p trit-ops -p trit-unsafe      # 27 / 29 / 41
cargo clippy -p trit-ops -p trit-unsafe -p trit-graph -p trit-orch --all-targets -- -D warnings
```

Single group: `cargo test -p trit-orch --test kernel suite_core::ternary_matrix`