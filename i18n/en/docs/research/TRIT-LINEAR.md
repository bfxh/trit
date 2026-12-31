# F₃ linear-form separation for arbitrary nonzero weights

Status: `[A]` exact bounds already proven in Lean (`lean/TritFormal/TritLinear.lean`, no `sorry` / custom axioms); covers only the abstract query model, does not claim CPU runtime advantage.

## Question

The previous `TRIT-PARITY` only proved the mod-3 sum `Σ xᵢ (mod 3)` where all coefficients are 1. Check rows of ternary checksums, linear sketches, and linear error-correcting codes generally carry nonzero weights:

\[
L_a(x) = \sum_i a_i x_i \pmod 3,\qquad a_i \in \{1,2\}.
\]

Do these linear forms also enjoy the same ternary linear measurement vs binary bit query separation?

## Theorem

Let `0 < n`, `a : Fin n → {1,2}`. Computing `L_a(x)`:

| Executor model | Worst-case count |
|---|---:|
| One F₃ linear measurement (returns one trit) | **1 time** |
| Bit queries of adaptive local Boolean predicate XOR | **exactly n+1 times** |
| Non-adaptive fixed bit queries | **exactly 2n times** |

Corresponding Lean theorem: `TritFormal.TritParity.Linear.weighted_separation`.

If the weights contain `n-k` zeros, only support `k>0` remains; the same coordinate scaling reduces the problem to the `k`-bit version, so the bounds become `k+1` / `2k` (zero-weight coordinates are ignorable; the Lean file first formalizes the full-support version without zero weights). When the linear form is zero, of course 0 times.

## Proof idea

Since `a` only takes `1,2`, the coordinate-wise map

\[
x_i \mapsto a_i x_i \pmod 3
\]

is a bijection on the valid ternary alphabet, and `a_i² = 1`, so it is an involution.

- For any local Boolean predicate `q_i`, define the pullback predicate `q_i'(x_i) = q_i(a_i x_i)`; then the XOR query result is unchanged: `dot q' x = dot q (scale a x)`.
- Applying this pullback to every mask of the decision tree / fixed query set leaves query count and depth literally unchanged, swapping the task between `L_a` and ordinary `total`.
- Thus all adaptive upper/lower bounds and fixed-query upper/lower bounds of `TRIT-PARITY` transfer verbatim.

Implemented in Lean as `pullMask`, `pullTree`, `pullQuery`, with transfer in both directions; `decodeScaled` gives the fixed-query `2n` upper bound.

## Meaning for checksums / linear sketches

- **One F₃ linear check row** is 1 F₃ linear measurement under the native ternary query model; with only binary bit queries allowed, as long as the row's support is `k`, adaptive needs at least `k+1` and fixed at least `2k`.
- For the **syndrome vector** of multiple check rows: each nonzero row is a linear function of the output, so any decision tree / fixed query set that computes the whole syndrome also satisfies each row's lower bound separately; native F₃ side needs `m` row-by-row measurements (one trit per row; if the measurement primitive can return `m` trits at once, they merge accordingly).
- **Concrete example in the repo**: the ternary Golay `[11,6,5]` (`crates/trit-ops/src/golay.rs`) check matrix `H = [-Bᵀ | I₅]` has 5 rows; checking column by column, `B` has exactly 5 nonzeros per column, so each row's support is 6. Thus the 5 syndrome trits under native F₃ measurement are 5 linear measurements; under the binary bit query model, the support-6 rows alone give a lower bound of at least `7` adaptive / `12` fixed queries for the whole syndrome (only a lower bound here, not claiming the exact value of the direct sum over rows). This is not a performance prediction for the existing Rust implementation: the CPU side still uses bit-planes/lookup tables.
- This is a dividend of the abstract measurement model, not one CPU implementations get automatically. When simulating F₃ arithmetic on a binary CPU with bit-planes + `popcount`, lookup tables, or word-level bit ops, `TRIT-PARITY`'s negative benchmark still applies: the previous round's new carry kernel did not beat dual-plane `popcount`. Realizing the separation here needs a native F₃ measurement/accumulation channel (or hardware/sensors natively having ternary states and priced under the measurement model), otherwise it is only an algorithmic comparison.

## Boundaries and unproven section

- Only full-support is proven; support compression for zero-weight coordinates is a mathematically straightforward induction; this time the `k`-variable version is not separately listed in Lean.
- Randomized success-rate bounds transfer via the same coordinate bijection (uniform input distribution stays uniform under a bijection); this time the randomized bound proof is not rewritten in Lean.
- Whether a multi-output syndrome has a stronger or weaker direct-sum exact complexity than the row-by-row bound is unstudied.
- CPU landing benchmark for weighted linear forms in [`TRIT-CPU.md`](TRIT-CPU.md): covers only two workloads, ternary Golay `[11,6,5]`
  syndrome and streaming mod-3 check, and keeps the negative result of on-the-fly packing `&[Trit]`; no native ternary device measurement.
- Does not concern general CPU time, circuit, storage, or energy advantages.

## Reproduce

```bash
cd lean
lake build TritFormal.TritLinear
```

Or check axioms:

```lean
import TritFormal.TritLinear
open TritFormal.TritParity.Linear
#print axioms weighted_separation
```