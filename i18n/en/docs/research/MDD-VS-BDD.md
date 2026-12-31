# Ternary-native MDD vs dual-rail BDD: head-to-head readings on the same function family

The first cut of direction ① (state space): the same batch of `Expr`, same semantics (Kleene), same variable order (first appearance),
`trit-mdd` (radix-3 native multi-valued decision diagram) and `trit-bdd` (2 bit/trit dual-rail BDD) each follow their own
construction path, measuring final canonical graph size and time.

## Methodology

- **MDD side** `mdd_nodes`: `Mdd::build_expr` (`Packing::ternary`, one trit per layer, radix 3),
  the number of nodes **reachable** from the root after construction (terminals not counted). `mdd9_nodes` is the same, but with `Packing::packed(vars, 2)`
  (two trits per layer, layer radix 9).
- **BDD side** `bdd_nodes`: `Quantified::nodes()` from `quantify_bdd_with(expr, &[], Quantifier::Exists, …)`,
  i.e. the number of BDD nodes for "expression = True" on the legal ternary domain under dual-rail encoding
  (including one `¬(t ∧ x)` legal-domain guard per variable).
  Note this is not the full ternary function: it does not include the "expression = Unknown" half; keep this in mind when reading.
- **Time**: `trit_bench::Bench`, same machine, 15 interleaved rounds, median (µs), including graph construction + node counting;
  both sides construct a new manager inside the closure and do not reuse hash tables across rounds.
- **Random family**: `SeedRng` with 20 fixed seeds, `leaves` is the number of expression leaves; the table reports the median.
- **Binary-domain control**: the same formulas with all variables marked binary (`trit-bdd`'s `binary_vars` builds only the `t` rail;
  `trit-mdd`'s `Packing::new(..., binary = 全 true, 1)` degrades to radix-2).
- Reproduction: `cargo bench -p trit-mdd --bench vs_bdd` (`crates/trit-mdd/benches/vs_bdd.rs`).
- Times are single-run median readings, with about ±20% rerun variation on the same machine; **node counts are deterministic**, bit-identical across reruns.

## Readings (same Linux cloud host, run mutually exclusively, 2026-12-16)

Ternary domain (all ternary variables, Kleene):

| family | n | mdd_nodes | bdd_nodes | mdd9_nodes | mdd_med_us | bdd_med_us | mdd9_med_us |
|---|---:|---:|---:|---:|---:|---:|---:|
| and_chain | 4 | 7 | 10 | 3 | 11.7 | 71.3 | 8.8 |
| and_chain | 6 | 11 | 14 | 5 | 19.0 | 122.6 | 16.5 |
| and_chain | 8 | 15 | 18 | 7 | 29.5 | 214.5 | 25.7 |
| and_chain | 10 | 19 | 22 | 9 | 40.0 | 321.7 | 36.0 |
| and_chain | 12 | 23 | 26 | 11 | 59.1 | 440.0 | 49.6 |
| or_chain | 4 | 7 | 13 | 3 | 8.9 | 62.4 | 7.7 |
| or_chain | 6 | 11 | 19 | 5 | 19.3 | 149.0 | 15.6 |
| or_chain | 8 | 15 | 25 | 7 | 29.8 | 264.1 | 25.7 |
| or_chain | 10 | 19 | 31 | 9 | 42.4 | 421.4 | 37.1 |
| or_chain | 12 | 23 | 37 | 11 | 64.9 | 606.5 | 55.7 |
| xor_chain | 4 | 7 | 10 | 3 | 9.0 | 58.0 | 7.9 |
| xor_chain | 6 | 11 | 14 | 5 | 17.9 | 135.1 | 15.3 |
| xor_chain | 8 | 15 | 18 | 7 | 36.6 | 282.4 | 33.7 |
| xor_chain | 10 | 19 | 22 | 9 | 51.4 | 430.2 | 44.5 |
| xor_chain | 12 | 23 | 26 | 11 | 57.3 | 571.4 | 50.0 |
| implies_chain | 4 | 7 | 18 | 3 | 10.0 | 61.2 | 8.3 |
| implies_chain | 6 | 11 | 28 | 5 | 21.7 | 137.2 | 18.0 |
| implies_chain | 8 | 15 | 38 | 7 | 37.2 | 254.2 | 32.4 |
| implies_chain | 10 | 19 | 48 | 9 | 56.0 | 383.1 | 48.9 |
| implies_chain | 12 | 23 | 58 | 11 | 88.7 | 532.8 | 69.3 |
| equiv_chain | 4 | 13 | 16 | 6 | 15.3 | 96.2 | 15.3 |
| equiv_chain | 6 | 23 | 24 | 11 | 36.6 | 231.4 | 33.6 |
| equiv_chain | 8 | 33 | 32 | 16 | 62.6 | 417.1 | 53.8 |
| equiv_chain | 10 | 43 | 40 | 21 | 94.9 | 639.7 | 81.2 |
| equiv_chain | 12 | 53 | 48 | 26 | 131.8 | 930.5 | 109.3 |
| majority3 | 3 | 7 | 11 | 4 | 11.1 | 75.9 | 10.9 |
| random | 5 | 8 | 13 | — | 20.4 | 154.9 | 22.1 (leaves=8) |
| random | 6 | 15 | 24 | — | 37.4 | 300.3 | 39.6 (leaves=12) |
| random | 8 | 27 | 35 | — | 50.4 | 398.3 | 53.0 (leaves=12) |
| random | 10 | 53 | 59 | — | 96.9 | 823.6 | 111.6 (leaves=16) |

Binary-domain control (`binary_vars` = all variables; `trit-bdd` builds only the `t` rail, `trit-mdd` uses radix-2):

| family | n | mdd_nodes | bdd_nodes | mdd_med_us | bdd_med_us |
|---|---:|---:|---:|---:|---:|
| and_chain | 12 | 12 | 14 | 28.4 | 17.2 |
| implies_chain | 12 | 12 | 14 | 26.0 | 16.9 |
| equiv_chain | 12 | 23 | 25 | 53.6 | 28.4 |
| majority3 | 3 | 4 | 6 | 6.6 | 6.1 |

## How to read

1. **`[A]` Ternary-native canonical graphs have fewer nodes on most function families**: among 30 ternary-family readings, 27 have
   `mdd_nodes ≤ bdd_nodes` (the 3 exceptions are all `equiv_chain n≥8`, see negative result 1);
   `implies_chain n=12` is 23 vs 58 (2.5×), `or_chain n=12` is 23 vs 37 (1.6×),
   while `and_chain`/`xor_chain` are 23 vs 26 (1.13×, nearly tied). **The dividend varies by more than 2× within the same batch of functions**,
   it is not a constant factor.
2. **`[B]` The size of the dual-rail tax depends on function structure**: `bdd_nodes` includes one `¬(t∧x)` legal-domain guard per variable
   (at n=12 the guards alone are a conjunction of 12 clauses); `and_chain` differs by only 3 nodes (23 vs 26);
   `implies_chain`'s 58 is 35 more than 23, extra structure created in the BDD by "Unknown through the dual-rail table".
3. **`[D]` The time gap includes implementation maturity and cannot all be credited to the radix**: the MDD side's `build_expr` memoizes by subtree pointer +
   hash cons; `trit-bdd`'s `Encoder` expands each gate as a 3×3 truth table, with no subtree memoization.
   Median time in the ternary domain is 5–10× faster for MDD (`and_chain n=12`: 59 vs 440 µs), but in the binary-domain control
   the dual-rail BDD overtakes it (17 vs 28 µs) — **this cannot be written as a radix conclusion that "MDD is 10× faster than BDD"**.
4. **`[A]` radix-9 halves the node count again**: `mdd9_nodes` for `and_chain n=12` is 11 (radix-3 is 23,
   BDD is 26), and time is slightly lower too (50 vs 59 µs); `equiv_chain n=12` is 26 vs 53. Packing two trits per layer
   is a genuinely usable knob, at the cost of 9-way branching in intra-layer `apply` (no loss at this table's scale).

### Negative results (on record)

- **For `equiv_chain` n≥8, dual-rail BDD actually has fewer nodes**: n=8 32 vs 33, n=10 40 vs 43, n=12 48 vs 53.
  In this function family MDD's 3-way layers are fatter than BDD's rail layers; **"ternary-native is always smaller" is false**; choose by function family.
- **Dual-rail BDD pays no tax on binary domains**: for binary variables `trit-bdd` builds only the `t` rail, with only 1–2 more nodes than radix-2 MDD,
  and overtakes it in time (see table above). When variables are actually binary, ternary-native has no structural advantage.
- **The `3^n` vs `4^n` exponential wall was not measured**: structured formulas up to n≤12 in this table do not reach the blow-up point on either side;
  "full ternary tree `3^n` leaves vs dual-rail `4^n` codewords" is currently proved only as a count on the Lean side (`TritFormal.TritMDD`'s
  `three_pow_lt_four_pow` / `invalidCodes_pos`); no real Rust-side function family has yet measured this gap
  as node count or time. That is the next target for this line.

## Boundaries

- The BDD side reads the node count of the "`expr = True` legal-domain BDD", not the full ternary function (missing the Unknown half),
  which is not the same object as the MDD side's "reachable nodes in the whole canonical graph"; the comparison is of magnitude, not node-by-node equivalence.
- Fixed variable order (first appearance) and Kleene semantics; variable ordering (the 4 static orders of `equivalent_bdd_best`)
  and Łukasiewicz / Bochvar were not tried.
- Time includes every implementation detail outside the `trit_bench` measurement framework (hash-table implementation, allocator, biodivine's
  manager design); only same-machine reproduction is valid, not cross-machine comparison.