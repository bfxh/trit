# Valid trit mod-3 sum: exact separation of adaptive and fixed linear queries

> Scope: for people researching query complexity, ternary representations and bit-plane implementations. Below compares **the same input, the same output**;
> the question is how many linear measurements are needed in the worst case, not how many seconds a general computer takes. Baseline `b4039a2d`, 2026-12-18.

## Conclusions and boundaries

[A/D] For any `n ≥ 1` and `x ∈ {0,1,2}ⁿ`, compute `S = Σ xᵢ mod 3`. Both parties know n,
both access input only through probes, and choosing probes/processing answers is free. The exact output is the remainder, not just one output rail.

| Each answer returns | Allowed measurements | Worst-case exact count |
|---|---|---:|
| One F₃ element | Any F₃ linear form | 1 |
| One bit | Any boolean function over positions chosen from previous answers, XORed | n+1 |
| One bit | Same power, but all queries fixed in advance, arbitrary decoding | 2n |

[A] `False, True, Unknown` here are three **algebraic labels** `0,1,2`, not K3 operations,
nor is `Ternary::index` treated as the remainder. Dual-rail `a=[x=1]`, `b=[x=2]`, only `00,10,01` are valid.
`dual_rail` connects to the original `TritMod3.val3`; `affine_local` shows that over the three valid points any local boolean function
is an affine expression in the two rails. So the binary side can query any XOR of all 2n rail bits at once, including constants; wider per-symbol
encodings give no extra power either. **Not allowed** to pre-store cross-symbol nonlinear digests. Both probes are global measurements,
not treating reading all trits as one memory access. If only `[S=r]` is required, F₃ is still one, binary adaptive
at least n, at most n+1 (`bit_lower` / `bit_upper`); do not apply the exact-equality bound for the full remainder to the decision bit.

[D] On non-empty input a constant cannot be correct; empty input takes 0, handled separately in Rust. The unconditional constant-vs-linear gap belongs only to
this query model. On an ordinary CPU two bit planes can be counted separately; no need to execute by tree. No derivation of circuit size,
BDD node count, storage, ordinary RAM time, energy, or any global superiority.

## First refute two overly strong inferences

- [A] The [original ANF result](TRIT-MOD3-DEGREE.md) and [PR 1572](https://github.com/bfxh/trit/pull/1572)
  take `11→0` over the whole `4ⁿ` code space. For `n=1,r=1` the table in `00,10,01,11` order is `0100`.
  Changing to `0101` gives `a`, valid values unchanged, top coefficient goes 1 to 0, degree 2 to 1.
  See `single_rail` and Rust `invalid_extension_counterexample`. The old text's exponent was the number of terms,
  not the degree. The other conjecture "full remainder must read 2n binary answers" is also refuted by an `n=2` 3-query tree.
- [D] The [MDD round 2](MDD-VS-BDD-ROUND2.md) and [PR 1561](https://github.com/bfxh/trit/pull/1561)
  did not obtain a graph-size separation of the same function `4ⁿ/3ⁿ`. Full tree, reduced graph, manager allocation, reachable nodes are not the same thing.
  `fair`'s MDD graph construction fixes Kleene, so rows of other algebras are not treated as evidence for the same task here.

Deduplication scope: searched public issues (171, including comments) and PRs (1,440 titles, bodies and statuses) at clone time,
full-directory index and topic review over docs, Lean, benchmarks, tests, found none of this set of three exact values. External search terms included
`parity decision trees MOD3`, `linear sketches`, `ternary input`, `limited adaptivity`.
Adjacent work includes [Direct Sums for Parity Decision Trees](https://doi.org/10.4230/LIPIcs.CCC.2025.16),
[Parity Decision Tree Complexity is Greater Than Granularity](https://arxiv.org/abs/1810.08668).
External screening was by search entries only, full paper texts could not be obtained; not used as proof premises, and no priority claimed.

## Key proof steps

[D] [TritParity](../../lean/TritFormal/TritParity.lean) defines `Tree.run`, `Tree.depth` and
`Tree.cost`. Each internal node of a finite decision tree may pick a whole new mask; leaves give the remainder directly.

1. **Construction.** The sum of the processed prefix is written `c+t (mod 3)`, c known, hidden bit t just a local function
   of the previous symbol, initial both 0. Appending a symbol asks only `q=t XOR a`:

   | Answer | New c | New t | Basis |
   |---|---|---|---|
   | 1 | c | `1-b` | `t+a=1` |
   | 0 | `c+2` | `[x=0]` | `2a-b ≡ -(a+b)`, and `ab=0` |

   At the end ask the hidden bit once more. `step`, `scan_spec`, `optimal_correct` give the full proof. Each actual
   query touches only two adjacent positions; Rust `protocol` takes only answers, the construction needs no explicit allocation of exponential subtrees.
2. **Any first query has a blind spot.** Each position has two symbols giving the same local answer; choosing independently yields a
   legal subcube of `2ⁿ` points on which the first query is constant. `hist_varies` proves that on each such cube the parities of the counts of the three remainders
   are not all equal (adding one coordinate mixes two cyclic shifts), so some remainder occurs an odd number of times.
   For any signed product weight, if every local weight sum is even, `divisibility` proves the weighted sum after any integer readout of a depth-d tree
   is divisible by `2ᵏ` when `d+k≤n`. The core is `split_mass`: write the doubled branch sum
   as four terms under the original weight and the query-flipped-sign weight; flipping signs preserves evenness. Hence remaining depth at least n.
   `hard_input` uses truncation of the tree to land the conclusion on an **actual legal input**, ruling out purely unreachable deep paths.
3. **Fixed measurements.** [TritSketch](../../lean/TritFormal/TritSketch.lean)'s `transport` moves all affine response differences
   of any two distinct 4-ary codewords simultaneously onto two legal inputs. Every nonzero two-bit difference can be
   given by a legal point pair; swapping the pair's direction leaves the XOR unchanged yet makes the remainder difference nonzero. So the affine
   extension of a correct fixed measurement must be injective on `4ⁿ` virtual points, though it need not give correct outputs on illegal points. `fixed_lower` closes
   with `4ⁿ ≤ 2ᵏ`; `read_all_correct` reads both rails to get equality. The total theorem is `Sketch.separation`.

### Even allowing errors cannot get constant-query

[D] `random_bound`: uniform input, independent random seed picks uniformly from a list of non-empty finite trees (repeats allowed),
each depth ≤ d. If success probability is P, then

```text
3P - 1 ≤ 2 (2ᵈ - 1) (2/3)ⁿ
P ≥ 2/3  ⇒  3ⁿ ≤ (2ᵈ - 1) 2ⁿ⁺¹
```

The proof uses integer counts throughout. A hit scores 2, a miss −1. The sum of scores over the three shifts is zero; multiplying by any local ±1
signs, the absolute value of the sum is at most twice the original maximum absolute value, so the leaf correlation sum is at most `2ⁿ⁺¹`. Then use
`split_mass` to induct on the tree: with uniform weights the constant term drops, giving `(叶数−1)·2ⁿ⁺¹`. Sum item by item over the list.
This gives a linear lower bound; `random64` gives at least 37 queries at n=64, not that 37 suffice.
If every input has success ≥ 2/3, the average necessarily satisfies it too; no expected stopping time or arbitrary non-uniform input is involved.

## Independent verification and binary-host readings

[D] [Rust example](../../crates/trit-mdd/examples/mod3_parity.rs)'s optimizer does not call the above construction.
The adaptive side enumerates all nonzero dual-rail masks, with remaining input set and budget as state, leaves pick the majority label; the fixed side
finds the minimum mask set covering all differently-colored-pair XOR differences. Neither side pre-fills the optimal count.

| n | optimal correct counts starting budget d from 0 (until first all-correct) | adaptive | fixed |
|---:|---|---:|---:|
| 1 | 1, 2, 3 | 2 | 2 |
| 2 | 3, 5, 8, 9 | 3 | 4 |
| 3 | 9, 13, 19, 24, 27 | 4 | 6 |

[B] **Turn the Q&A sequence into one whole-word addition.** Little-end first, `A,B` are two 64-bit planes,
`P=0xaaaaaaaaaaaaaaaa`. Let `G=(~A)&(B XOR P)`, add `(A|G)+G` with overflow.
The carry is exactly the hidden bit XOR the parity of the current bit index, so the low 64-bit result XOR P is the 64 q's,
and the overflow bit is the final t. One word's remainder is `(popcount(q)+t+2) mod 3` (`−64 ≡ 2`).
Restart per word, pad the tail with zeros. `Carry.ripple`, `Carry.word64` verify the natural-number equations; they are not
a refinement proof from Rust to machine code. Compared with direct two-plane popcount, the source does one fewer count per word, yet adds
logic ops and overflow handling; no claim that assembly instruction count or runtime must drop.

[B] Independent scalar mod-3 benchmark compared all 265,720 inputs for `n=0..11`; also tested cross-word, all-constants,
single-point, alternating, million-bit and 10,000 fixed-seed random words for every response and final bit.
`planes` directly takes `popcount(A)+2·popcount(B)` mod; `packed` is the carry kernel,
`adaptive` simulates query by query. All three read the same packed `TriVec`, conversion not counted.

2026-12-18, Windows 10.0.26300.10251, i7-13650HX, rustc 1.100.1, release native instruction set.
Fixed seed `0x59e1349aee352601`, hot input; each group 9 runs rotating order, taking median. Each timing calls
`max(2, floor(B/n))` times, first two columns B=2²⁶, per-query B=2²⁰, all converted to ns/trit.
5 independent serial groups, each column takes the group median, the last column parentheses are min and max across groups.

| n | planes | packed | adaptive | planes/packed (larger favors packed) |
|---:|---:|---:|---:|---:|
| 64 | 0.05082 | 0.05429 | 2.00443 | 0.907 (0.671–0.946) |
| 4096 | 0.00494 | 0.00693 | 3.90854 | 0.728 (0.683–0.748) |
| 65537 | 0.00448 | 0.00608 | 5.62898 | 0.734 (0.658–0.875) |
| 1048576 | 0.00456 | 0.00621 | 5.70402 | 0.743 (0.685–0.745) |

**Negative result [B]**: all 20 serial size×group readings are worse than direct two-plane counting. Another trial run concurrent with
the full-workspace tests gave 1.324/1.260/1.995/0.780 at the four sizes 64/4096/65537/1048576, direction unstable;
no speedup claimed from it. Not core-pinned, not a cold-cache or external-storage throughput measurement, real hardware should re-measure.

## Reproduce

At repo root, use Lean 4.37.1 matching `lean/lean-toolchain`, Rust, Python and an available
C compiler. Below is bash; for the whole workspace put the Cargo target directory on a disk with enough space.

```bash
(cd lean && lake build)
(cd lean && printf '%s\n' 'import TritFormal' 'open TritFormal.TritParity' \
  '#print axioms Sketch.separation' '#print axioms hard_input' '#print axioms bit_lower' \
  '#print axioms random_bound' '#print axioms random64' '#print axioms Carry.word64' | lake env lean --stdin)
python scripts/lean_axioms.py
python scripts/lean_proof_triple.py
cargo test --locked -p trit-mdd --example mod3_parity
cargo test --locked -p trit-mdd
for i in 1 2 3 4 5; do
  RUSTFLAGS="-C target-cpu=native" cargo run --locked --release -p trit-mdd --example mod3_parity || exit 1
done
cargo test --workspace --locked --no-fail-fast
cargo test -p trit-policy --test frontier_design
python scripts/module_budget.py
python scripts/sync_handoff_snapshot.py --check
```

## Unproven column

- [D] The general exact depth for a single decision bit lies between n and n+1; the randomized bound has no matching upper bound; finite-round adaptive tradeoffs unsolved.
- [D] The two optimal counters only go up to n=3. General conclusions rely on Lean induction and counting, not extrapolating small samples.
- [B] No end-to-end refinement from Rust pointers and tail invariants to Lean yet; formalized implementation and compile bridge still needed.
- [A/D] Excludes nonlinear global probes, native device speed and energy; historical priority needs further full-text reading and independent peer review.