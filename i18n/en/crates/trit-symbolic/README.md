# trit-symbolic

Experimental-layer crate (`publish = false`): ports the small **deterministic symbolic solver** core from Z-Hive v1.1 into `bfxh/trit`. The default integer type is balanced ternary `TritInt` (digit ∈ {-1, 0, +1}); the same rationals, polynomials, and solvers are generic over quaternary `QuatInt` (sign-magnitude, digit ∈ {0,1,2,3}) through `ExactInt` for cross-audit and speed comparison.

> This is not a general CAS, nor a port of the complete 14-family set; it is a small core that is usable, testable, and auditable.

## Optimization notes (round 2)

While keeping the ternary and quaternary implementations independent, several result-preserving optimizations were applied to hot paths:

- `TritInt`/`QuatInt` use a safe **stack inline buffer** (up to 24 digits), so small-integer arithmetic and solver intermediates no longer allocate a `Vec` per operation; larger values fall back to the heap.
- Balanced-ternary add/sub use a small `[-3,3]` lookup table for `digit + carry`; multiplication and `mul_i64` normalization use a `[-256,256]` table, avoiding per-digit `rem_euclid(3)` / `/3`.
- `TritInt::from_i64` now uses a direct digit loop instead of encoding to a string first; `to_i64` also accumulates directly with a final `try_from` range check.
- Added `ExactInt::mul_i64`; `factorial` uses the O(digits) scalar-multiply fast path and `binomial` drops an unnecessary clone.
- `Rat`: skips `to_i128`+gcd round-trips when the denominator is 1 or the numerator is 1; same-denominator add/sub and integer multiply/divide take lower-allocation fast paths.
- `Poly`: `eval` runs from the highest-degree term downward and `mul` skips zero coefficients; `TritInt::cmp_abs` compares magnitudes without allocating.

## Modules

| File | Contents |
| --- | --- |
| `src/exact_int.rs` | `ExactInt` trait: lets `Rat`/`Poly`/solvers reuse one implementation across ternary and quaternary; includes a default `mul_i64` |
| `src/trit_int.rs` | `TritInt`: balanced-ternary integer with 24 inline digits plus heap overflow; table-driven add/sub and normalization; `from_i64`/`to_i64` cross-checked against `trit-codec::balanced`; signed ordering and `mul_i64` regression tests |
| `src/quat_int.rs` | `QuatInt`: quaternary integer (sign-magnitude, low digit first in 0..3) with 24 inline digits; carry/digit extraction use `&3`/`>>2` |
| `src/rational.rs` | `Rat<I>`: exact rational whose numerator and denominator are integers in the same base; default `Rat<TritInt>`; same-denominator and integer fast paths |
| `src/poly.rs` | `Poly<I>`: rational-coefficient polynomials with Horner evaluation, synthetic division, rational-root theorem, factorization, expansion, derivative/integral |
| `src/exact.rs` | Generic `*_in<I>` plus default ternary wrappers: Fibonacci and prefix sum, factorial, binomial, primality |
| `src/lib.rs` | Generic `solve_quadratic_in` / `solve_linear_2x2_in`, with ternary and quaternary wrappers |
| `src/bin/zsolve.rs` | Manual CLI and examples |
| `src/bin/quat_audit.rs` | Full ternary-vs-quaternary cross-audit (integers/equations/polynomials/sequences) |
| `src/bin/zbench.rs` | Ternary-vs-quaternary microbenchmarks (release mode) |

## Running

```bash
cargo test -p trit-symbolic
cargo run -p trit-symbolic --bin zsolve
cargo run --release -p trit-symbolic --bin quat_audit
cargo run --release -p trit-symbolic --bin zbench
```

Current `quat_audit` result: 206,057 checks with 0 mismatches (20,000 random integer pairs, 3,000 quadratic equations, 2,000 2x2 systems, 405 polynomials, 624 sequence/combinatorial cases). It caught a real bug: `TritInt::cmp_signed` reversed the ordering for negative values of equal digit length (for example, -4 was judged greater than -2); a regression test was added after the fix. A re-audit after optimization still reports 0 mismatches.

The second-round `zbench` results (versus the first version): ternary int_add about 3.5x, int_mul about 1.9x, quadratic about 2.0x, linear about 2.3x, factor_string about 4.2x, poly ops about 4.5x, fib(120) about 2.3x, factorial(100) about 4.0x, binomial(40,20) about 5.1x; quaternary numbers also generally dropped (factor_string / poly ops about 3x, factorial about 2.6x), while fib is flat/slightly slower due to inline overhead and int_mul is flat. Full numbers are in `trit_symbolic_speed_results.md` in the project directory.

Note: after optimization the quaternary and ternary paths each win some benchmarks (ternary is faster on factor_string and binomial; quaternary is faster on add, mul, quadratic, linear, fib, factorial; poly ops are essentially tied), so single microbenchmarks should no longer be interpreted through a theoretical base-representation limit. The only second-round item that did not improve was quaternary `fibonacci(120)` (about +9%) because values quickly exceed the 24-digit inline threshold and inline copying slightly outweighs the savings.

## Boundaries

- No floating point and no neural-network weights; results depend only on the inputs and exact arithmetic.
- Big integers grow automatically in the corresponding base's digits, spilling to `Vec` beyond 24 digits; `to_i64`/`to_i128` return `None` out of range.
- Helper steps such as `isqrt_exact` and `gcd` fall back to `i128` for range checks; state, polynomials, and rationals are built on `TritInt`/`QuatInt`.
- The outer loops of prime counting and primality testing use `u32`/`u64` counters.
