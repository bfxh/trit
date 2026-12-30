# F₂ degree blow-up vs F₃ quadratic for "sum of n trits mod 3"

Lean file: `lean/TritFormal/TritMod3.lean` (zero Mathlib, pure core Lean 4.37.1,
imported by `TritFormal.lean`). Numerical reproduction: `scripts/trit_mod3_repro.py`.

## Conclusion (classified first)

**[A] Representation layer**: the same predicate `valEq a b c` (sum of `n` trits `≡ c (mod 3)`),
over the **same `2n` boolean input bits** (dual-rail tracks: `a` rail `+1`, `b` rail `+2`, illegal code `(1,1)` extended as `0`):

- Read over **F₂** (each bit is a GF(2) element), its algebraic normal form (ANF) degree is **linear**:
  for `c = 1, 2`, the full monomial (all `2n` variables) has coefficient `1`, degree = `2n`;
  for `c = 1`, the number of nonzero small terms is at least `2^(n−1) − 1`. The binary baseline is the F₂ ANF on the same truth table,
  with the same inputs and same bit width, with no byte-budget difference.
- Read over **F₃** (embedding `aᵢ, bᵢ ∈ {0,1}` into F₃), the same predicate is a polynomial of degree ≤ 2:
  `val3 a b = Σᵢ(aᵢ − bᵢ) mod 3` is linear, and the indicator function composes with a quadratic polynomial
  `1+2t²` / `2t²+2t` / `2t²+t` (`c = 0,1,2`).

Mechanism (a representation-layer fact): dual-rail encoding of each trit with two bits `(a,b)` compresses three states into two GF(2)
boolean rails; carry/wrap-around of sum mod 3 expands to full degree over F₂; moving back to the F₃ value domain leaves only a linear form
plus a univariate quadratic. This is a difference in algebraic shape, not a runtime reading (see the boundary section at the end).

## Model and notation

| Notation | Meaning |
|---|---|
| `BV m` | `Fin m → Bool`, a single boolean assignment |
| `val3 a b` | `(card a + 2·card b) % 3`: the sum of `n` trits (`(1,1) ↦ 0` natural zero extension) |
| `valEq a b c` | indicator boolean function for `val3 a b == c` |
| `anf2 f Sa Sb` | Möbius coefficient of `f` over the `2n` variables of both rails: `parity (subSum2 f Sa Sb)` |
| `W n c` | count of `valEq · · c` over all `4^n` assignments |

## Lean theorems

| Theorem | Content |
|---|---|
| `valEq_full_coeff` | `n ≥ 1`, `c ∈ {1,2}`: the full monomial (all `2n` variables) has ANF coefficient = `true` ⇒ degree = `2n` |
| `valEq_full_coeff_zero` | `n ≥ 1`, `c = 0`: full monomial coefficient = `false` ⇒ degree ≤ `2n − 1` |
| `valEq_sparsity_ge` | `n ≥ 1`, `c = 1`: number of nonzero ANF small terms ≥ `2^(n−1) − 1` (exponentially dense) |
| `indicator_quadratic` | For `t, c < 3`: `F3Quad.eval (indCoeff c) t == 1 ↔ t == c` (3×3 exhaustive check) |
| `valEq_quadratic` | For any `a b : BV n`, `c < 3`: `valEq a b c = (F3Quad.eval (indCoeff c) (val3 a b) == 1)` |

Supporting lemmas (all in the same file): `W_succ` / `W_succ_zero|one|two` (count recurrence
`W_{n+1}(c) = 2W_n(c) + W_n(c+1) + W_n(c+2)`), `W_parity` (for `n ≥ 1`,
`W n 0` even, `W n 1` and `W n 2` odd), `pvec_period` (parity vector of subset-size mod 3 counts has
period 3), `A_succ0|1|2` / `A_sum` / `A01_ge` (subset counts by `card mod 3`),
`cnt2_ge_cnt_empty` (the slice with fixed `Sb = ∅` gives a lower bound on the total nonzero count).

Axiom footprint: `#print axioms` shows the main theorems depend only on `[propext, Classical.choice, Quot.sound]`
(`indicator_quadratic` has no axioms, `valEq_quadratic` depends only on `propext`); no `sorry`,
no `axiom`, no `native_decide`.

## Numerical reproduction (not a Lean theorem)

`python3 scripts/trit_mod3_repro.py` performs the Möbius transform directly for `n = 1..4` (an
independent path besides `decide`). Columns: `degree` = degree of the highest nonzero coefficient, `monomials` = number of nonzero ANF coefficients,
`W` = number of assignments whose sum equals `c`, `anf_full` = full-monomial coefficient, `slice_nonzero` = number of nonzero coefficients
on the `Sb = ∅` slice.

| n | c | degree | monomials | W | W mod 2 | anf_full | slice_nonzero |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 0 | 1 | 3 | 2 | 0 | 0 | 2 |
| 1 | 1 | 2 | 2 | 1 | 1 | 1 | 1 |
| 1 | 2 | 2 | 2 | 1 | 1 | 1 | 0 |
| 2 | 0 | 3 | 11 | 6 | 0 | 0 | 4 |
| 2 | 1 | 4 | 10 | 5 | 1 | 1 | 2 |
| 2 | 2 | 4 | 10 | 5 | 1 | 1 | 1 |
| 3 | 0 | 5 | 43 | 22 | 0 | 0 | 7 |
| 3 | 1 | 6 | 42 | 21 | 1 | 1 | 4 |
| 3 | 2 | 6 | 42 | 21 | 1 | 1 | 4 |
| 4 | 0 | 7 | 171 | 86 | 0 | 0 | 12 |
| 4 | 1 | 8 | 170 | 85 | 1 | 1 | 9 |
| 4 | 2 | 8 | 170 | 85 | 1 | 1 | 10 |

Closed forms self-checked by the script (numerical observations for `n ≤ 4` only; Lean proves only degree `2n` and the exponential lower bound, not the closed forms):
for `c = 1,2`, degree = `2n`, number of nonzero small terms = `(2/3)(4^n − 1)`; for `c = 0`, degree =
`2n − 1`, number of nonzero small terms = `(2·4^n + 1)/3`; `slice_nonzero` agrees with `A n 0 + A n 1 − 1`
(`c = 1`), and is `≥ 2^(n−1) − 1`.

## Proof skeleton

1. Full-monomial coefficient = parity over all assignments: `anf2_full` reduces `anf2 f (full n) (full n)` to
   `parity (W n c)`.
2. The recurrence for `W` splits by the 4 `(a₀,b₀)` values of the first trit, contributing `0,1,2,0` (`W_succ`),
   then proves that for `n ≥ 1` the parity vector stabilizes from `(0,1,1)` (`W_parity`).
3. The density lower bound uses the `Sb = ∅` slice: `anf2 f Sa ∅` is the parity of the number of subsets of `Sa` with `|T| ≡ c (mod 3)`,
   computed from `bvec` (`(a,b,c) ↦ (a⊕c, b⊕a, c⊕b)`) as a period-3 parity vector
   (`pvec_period` / `pvec_p1_iff`).
4. The number of `Sa` with a nonzero slice is counted with `A n r` (number of vectors with `card ≡ r (mod 3)`):
   `A (n+1) 0 + A (n+1) 1 = 2^n + A n 0 ≥ 2^n`, so the number of nonzero slices on the `Sa` side is
   ≥ `2^(n−1) − 1`; `cnt2_ge_cnt_empty` then lifts the slice count to the count over all `(Sa,Sb)`.
5. On the F₃ side, `indicator_quadratic` runs `decide` over the 9 combinations of `t,c ∈ {0,1,2}`,
   and `valEq_quadratic` substitutes `val3 a b < 3`.

## Boundaries

- Full degree depends on zero extension. For `n=1,c=1`, the default predicate is `a XOR (a AND b)`; choosing `a`
  instead is identical on the three legal codes, reducing the degree to 1. See [legal-domain query separation](TRIT-PARITY.md).
- Only algebraic shape is proved (ANF degree, lower bound on nonzero small terms, F₃ degree ≤ 2); the Rust implementation is not modeled, nor
  are these runtime/throughput readings: F₃ polynomial operations must still be emulated on binary hardware, and an algebraic degree gap does not directly
  equal runtime. Any performance comparison follows the same-machine reading methodology in `docs/research/MDD-VS-BDD-ROUND2.md`.
- Exact closed forms for monomial counts were checked only in the `n ≤ 4` reproduction of `scripts/trit_mod3_repro.py`; Lean proves
  full degree (`c=1,2`), the zero full-monomial coefficient for `c=0`, and the `2^(n−1) − 1` lower bound.
- The dense lower bound for `c = 2` and the exact degree `2n − 1` for `c = 0` are not separately proved in Lean
  (`c = 0` only proves the full monomial is 0, i.e. degree ≤ `2n − 1`).