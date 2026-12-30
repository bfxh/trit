# Ternary-native MDD vs dual-rail BDD (round 2): fair caliber, exponential wall and radix sweep

Continues the three unaddressed targets listed in [MDD-VS-BDD.md](MDD-VS-BDD.md): on the BDD side `Encoder` adds subtree memoization and completes
the **full ternary function** caliber (`True` half + `Unknown` half, taking the best of four static orders), measuring the `3^n vs 4^n`
count gap as actual node counts, and sweeping `Packing::packed`'s packing width (radix 3 / 9 / 27).

## New API calibers this round

- **`trit-bdd::function_bdd_nodes(expr, alg, binary_vars, request)`**: returns
  `FunctionNodes { true_nodes, unknown_nodes, total_nodes }`. Both halves counted by `Bdd::size()` (non-constant = internal nodes + 2 terminals, constant false = 1), excluding valid-domain guards
  (dual-rail illegal code `(t, x) = (1, 1)` falls to `False` in both halves). The old document's `bdd_nodes`
  only measured the guarded half "= True", cannot be mixed with the new caliber.
- **`function_bdd_nodes_from_table(vars, values)`**: numbered by `trit_eval::assignment_index`
  (`False=0, True=1, Unknown=2`, `vars[0]` lowest bit, length `3^n`) builds a dual-rail BDD directly from the full truth table; **`boolean_bdd_nodes_from_table(vars, bits)`**: ordinary `m`-bit boolean random function
  (length `2^m`, `vars[0]` lowest bit) as binary worst-case baseline.
- **`trit-mdd::Mdd::from_truth_table(values)`**: same numbering convention, bottom-up reduction and sharing via `Mdd::mk`,
  building a canonical MDD (supports only full ternary packing, binary slots return `MddError::Malformed`, see `crates/trit-mdd/tests/truth_table.rs`).
- **`Encoder` memoization**: `trit-bdd`'s encoder caches already-encoded subtrees keyed by `Expr` node address,
  building no longer expands gate by gate ( `encode` / `binary_op` changed to `&mut self`, external API unchanged).
- Recompute: `cargo bench -p trit-mdd --bench fair | wall | radix`
  (`crates/trit-mdd/benches/{fair,wall,radix}.rs`, 2026-12-17 on the same Linux cloud host run exclusively,
  time fluctuates about ±20%; node counts are deterministic).

## Reading 1: full ternary function caliber (Kleene, best of four static orders)

`mdd_nodes` = reachable internal nodes of radix-3 MDD; `bdd_nodes` = total nodes of the full function in first-appearance order
(`total_nodes`); `bdd_best` = minimum total nodes among `Appearance / Reverse / FrequencyDesc / FrequencyAsc`.

| family | n | mdd_nodes | bdd_nodes | bdd_best | best_order | mdd_us | bdd_us |
|---|---:|---:|---:|---:|---|---:|---:|
| and_chain | 4 | 7 | 29 | 29 | appearance | 13.4 | 56.3 |
| and_chain | 6 | 11 | 43 | 43 | appearance | 22.9 | 111.3 |
| and_chain | 8 | 15 | 57 | 57 | appearance | 33.2 | 190.7 |
| and_chain | 10 | 19 | 71 | 71 | appearance | 58.0 | 296.2 |
| and_chain | 12 | 23 | 85 | 85 | appearance | 63.6 | 405.2 |
| or_chain | 4 | 7 | 31 | 28 | reverse | 12.4 | 62.0 |
| or_chain | 6 | 11 | 47 | 40 | reverse | 21.6 | 131.7 |
| or_chain | 8 | 15 | 63 | 52 | reverse | 34.1 | 253.1 |
| or_chain | 10 | 19 | 79 | 64 | reverse | 46.4 | 377.3 |
| or_chain | 12 | 23 | 95 | 76 | reverse | 72.8 | 547.9 |
| xor_chain | 4 | 7 | 27 | 25 | reverse | 12.6 | 57.8 |
| xor_chain | 6 | 11 | 39 | 35 | reverse | 21.0 | 127.3 |
| xor_chain | 8 | 15 | 51 | 45 | reverse | 35.9 | 233.0 |
| xor_chain | 10 | 19 | 63 | 55 | reverse | 46.1 | 352.4 |
| xor_chain | 12 | 23 | 75 | 65 | reverse | 65.4 | 505.1 |
| implies_chain | 4 | 7 | 35 | 34 | reverse | 13.8 | 61.3 |
| implies_chain | 6 | 11 | 51 | 51 | appearance | 27.3 | 131.0 |
| implies_chain | 8 | 15 | 67 | 67 | appearance | 43.6 | 231.9 |
| implies_chain | 10 | 19 | 83 | 83 | appearance | 64.1 | 336.8 |
| implies_chain | 12 | 23 | 99 | 99 | appearance | 94.4 | 500.1 |
| equiv_chain | 4 | 13 | 45 | 45 | appearance | 19.1 | 99.1 |
| equiv_chain | 6 | 23 | 73 | 73 | appearance | 42.2 | 228.0 |
| equiv_chain | 8 | 33 | 101 | 101 | appearance | 69.3 | 392.2 |
| equiv_chain | 10 | 43 | 129 | 129 | appearance | 100.1 | 606.1 |
| equiv_chain | 12 | 53 | 157 | 157 | appearance | 135.2 | 858.7 |
| majority3 | 3 | 7 | 29 | 29 | appearance | 15.5 | 79.8 |

Three algebraic semantics (n=8, majority3 is n=3; `bdd_best` also best of the four orders):

| alg | family | n | mdd_nodes | bdd_nodes | bdd_best |
|---|---|---|---:|---:|---:|
| Kleene | implies_chain | 8 | 15 | 67 | 67 |
| Kleene | equiv_chain | 8 | 33 | 101 | 101 |
| Kleene | xor_chain | 8 | 15 | 51 | 45 |
| Kleene | majority3 | 3 | 7 | 29 | 29 |
| Łukasiewicz | implies_chain | 8 | 15 | 81 | 81 |
| Łukasiewicz | equiv_chain | 8 | 33 | 125 | 125 |
| Łukasiewicz | xor_chain | 8 | 15 | 91 | 80 |
| Łukasiewicz | majority3 | 3 | 7 | 29 | 29 |
| Bochvar | implies_chain | 8 | 15 | 68 | 68 |
| Bochvar | equiv_chain | 8 | 33 | 83 | 83 |
| Bochvar | xor_chain | 8 | 15 | 51 | 45 |
| Bochvar | majority3 | 3 | 7 | 28 | 28 |

Equivalence decision + counterexample extraction (`decide_equiv` vs `equivalent_bdd_with`, neither has valid-domain guards;
`nodes` is **difference-graph** size, MDD side excludes terminals, BDD side includes terminals; printed only when both engines agree):

| pair | verdict | mdd_nodes | bdd_nodes | mdd_wit | bdd_wit | mdd_us | bdd_us |
|---|---|---:|---:|---|---|---:|---:|
| and_vs_or_8 | differ | 142 | 57 | true | true | 70.7 | 486.8 |
| and_left_vs_right_8 | equiv | 64 | 1 | false | false | 70.5 | 371.6 |
| implies_vs_and_8 | differ | 92 | 48 | true | true | 77.6 | 464.8 |
| majority3_swap | equiv | 16 | 1 | false | false | 29.6 | 168.2 |

## Reading 2: `3^n vs 4^n` exponential wall

`mdd` = node count of radix-3 MDD built by `from_truth_table`; `bdd_t / bdd_u / bdd_all` =
True half / Unknown half / total of dual-rail BDD built from the same ternary truth table; `bin_bdd` =
BDD built from a random truth table over **2n independent boolean variables** (table length `4^n`, `n>10` not run).

| n | 3^n | 4^n | mdd | bdd_t | bdd_u | bdd_all | bin_bdd | mdd_us | bdd_us | bin_us |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 4 | 81 | 256 | 27 | 43 | 33 | 76 | 75 | 14.8 | 9.2 | 10.7 |
| 6 | 729 | 4 096 | 145 | 226 | 228 | 454 | 733 | 68.1 | 41.6 | 92.6 |
| 8 | 6 561 | 65 536 | 1 100 | 1 364 | 1 365 | 2 729 | 8 313 | 840.3 | 313.5 | 1 352.4 |
| 10 | 59 049 | 1 048 576 | 8 849 | 8 523 | 8 471 | 16 994 | 107 070 | 8 536.6 | 2 238.6 | 19 618.4 |
| 12 | 531 441 | 16 777 216 | 48 180 | 66 320 | 66 309 | 132 629 | — | 76 783.3 | 18 933.0 | — |

## Reading 3: radix packing width sweep

`Packing::packed(vars, group)`: `group=1/2/3` → level radix `3/9/27`. `nodes` = reachable node count;
`bytes` = sum of payload `24 + 4 × 层基数` for `Node { level: u32, children: Box<[NodeId]> }`
(excluding hash cons table and allocator header); `us` = build median. Each cell written as `g1 / g2 / g3`.

| family | n | nodes (g1/g2/g3) | bytes (g1/g2/g3) | us (g1/g2/g3) |
|---|---:|---|---|---|
| and_chain | 6 | 11 / 5 / 3 | 396 / 300 / 396 | 23.4 / 20.3 / 23.6 |
| and_chain | 10 | 19 / 9 / 7 | 684 / 540 / 732 | 60.6 / 42.1 / 52.1 |
| and_chain | 12 | 23 / 11 / 7 | 828 / 660 / 924 | 63.8 / 56.1 / 72.5 |
| or_chain | 6 | 11 / 5 / 3 | 396 / 300 / 396 | 21.0 / 19.2 / 23.9 |
| or_chain | 10 | 19 / 9 / 7 | 684 / 540 / 732 | 43.9 / 40.4 / 51.9 |
| or_chain | 12 | 23 / 11 / 7 | 828 / 660 / 924 | 61.3 / 54.3 / 70.4 |
| xor_chain | 6 | 11 / 5 / 3 | 396 / 300 / 396 | 21.1 / 19.2 / 23.6 |
| xor_chain | 10 | 19 / 9 / 7 | 684 / 540 / 732 | 44.0 / 40.8 / 51.9 |
| xor_chain | 12 | 23 / 11 / 7 | 828 / 660 / 924 | 60.5 / 54.7 / 70.9 |
| implies_chain | 6 | 11 / 5 / 3 | 396 / 300 / 396 | 26.4 / 22.6 / 27.9 |
| implies_chain | 10 | 19 / 9 / 7 | 684 / 540 / 732 | 65.1 / 58.0 / 74.0 |
| implies_chain | 12 | 23 / 11 / 7 | 828 / 660 / 924 | 92.1 / 80.5 / 111.1 |
| equiv_chain | 6 | 23 / 11 / 6 | 828 / 660 / 792 | 40.4 / 37.4 / 44.6 |
| equiv_chain | 10 | 43 / 21 / 15 | 1 548 / 1 260 / 1 596 | 106.0 / 90.1 / 107.3 |
| equiv_chain | 12 | 53 / 26 / 16 | 1 908 / 1 560 / 2 112 | 150.5 / 118.9 / 155.3 |
| majority3 | 3 | 7 / 4 / 1 | 252 / 168 / 132 | 15.1 / 14.7 / 14.4 |

## Reading

1. **`[A]` After leveling the caliber, the full ternary function's node gap is larger than the old table**: all 26 Kleene readings
   `mdd_nodes < bdd_best`; `and_chain n=12` 23 vs 85 (3.7×), `implies_chain n=12`
   23 vs 99 (4.3×), `or_chain n=12` 23 vs 76 (3.3×), `equiv_chain n=12` 53 vs 157 (3.0×),
   `majority3` 7 vs 29 (4.1×). The old table's `and_chain n=12` only differed 23 vs 26 because the old caliber counted only
   the guarded half "= True"; the full function must count both halves. Four static orders bring BDD back at most 20%
   (`or_chain n=12` 95→76, `xor_chain n=12` 75→65), reordering cannot save it.
   Under three semantics (Ł3 / B3) the gap is the same order, `equiv_chain` under Ł3 is 33 vs 125 (3.8×).
2. **`[B]` The gap comes from the dual-rail representation itself**: for the same ternary function, dual-rail BDD needs two layers of boolean variables per trit,
   two halves (True/Unknown) each build a graph, `bdd_all = bdd_t + bdd_u` is basically a 2× relation;
   ternary-native MDD has one ternary layer, builds one graph. Functions like `and_chain` that add only one branch per layer,
   dual-rail still needs 85 nodes, a real encoding tax, not implementation slowness.
3. **`[D]` The time gap on formula families is an implementation dividend, not a radix conclusion**: after `Encoder` memoization,
   Kleene formula-family MDD is still 3–6× faster (`equiv_chain n=12` 135 vs 859 µs, `and_chain n=12`
   64 vs 405 µs); but **building from a full truth table reverses it**: in `wall`, `n=12` MDD 76.8 ms,
   BDD 18.9 ms, MDD 4× slower — `from_truth_table` allocates a `Vec` + `HashMap<Box<[NodeId]>>` per node,
   the BDD side uses a `u32` node table. This counts implementation maturity, not MDD's inherent cost.
4. **`[A]` radix-9 is currently the best default tier, radix-27 only for leaf packing**: `group=2` halves the nodes in
   all 12-variable readings (`and_chain` 23→11, `equiv_chain` 53→26), lowest bytes
   (660 vs 828 / 924), and lowest time (56.1 vs 63.8 / 72.5 µs); `group=3` nodes drop further
   (7 / 16) but 27-way `apply` branches make bytes and time rise again. `majority3` (3 variables) is the exception:
   `group=3` collapses to 1 node in one layer, 132 bytes. Recommend default `group=2`, short functions with ≤ 3 variables can use
   `group=3`.

### Negative results (kept on record)

- **Could not measure a `3^n vs 4^n` exponential wall for the same function**: for `n=4..12` both MDD and dual-rail BDD grow with `3^n`
  (`mdd / 3^n` drops from 0.33 to 0.09, `bdd_all / 3^n` from 0.94 to 0.25), BDD does not blow up as `4^n` — dual-rail illegal code `(1,1)` falls directly to `False` when building from the truth table, the same ternary function
  has only `3^n` legal leaves. `4^n` only appears when treating `2n` rail bits as **independent boolean variables**: `bin_bdd`
  `n=10` 107 070 nodes, 6.3× the same-table `bdd_all`, 12.1× MDD; but that is another function,
  cannot write "MDD saves `(4/3)^n` over BDD". Lean's `three_pow_lt_four_pow` proves the count gap,
  not the graph-size gap of the same function.
- **Equivalence decision node accounts shrink**: on the difference graph BDD is instead smaller (`and_vs_or_8` 57 vs 142,
  `implies_vs_and_8` 48 vs 92), because MDD difference graph expands by ternary layers, BDD difference is a boolean graph;
  both sides agree on conclusions and counterexample existence (`and_left_vs_right_8`, `majority3_swap` judged equivalent, BDD difference
  degenerates to 1 constant-false terminal). Time is still MDD 3–6× faster, also includes implementation factors.
- **`bin_bdd` at n=12 not run**: table length `4^12 = 16.7M`, skipped this round; marked `—` in `wall` table.

## Boundaries

- MDD node count excludes terminals (3 terminals `F/U/T`), BDD node count by `Bdd::size()` includes terminals
  (1–2 nodes difference, no impact on 3–4× gaps); neither is weighted node count or memory bytes.
- `wall` random family runs one fixed-seed table per `n`; reads that table's node count, not an expected value.
- Full-function caliber has no valid-domain guards: compares "canonical graphs of the same ternary function under two representations", excluding
  the logic guarding dual-rail against illegal states; real circuits with dual-rail encoding must add those guards separately (more `[B]`).
- Time includes all implementation details beyond `trit_bench` (allocator, hash table, node table layout), only recomputable on the same machine.