# `prove --normalize`: rational function normal form and equivalence

`trit prove --normalize "<expr>"` reduces a single expression to the **simplest rational form** over `Z[x…q]`:
numerator and denominator are each expanded into sparse polynomials, integer content and the multivariate greatest common divisor are cancelled, and the denominator's leading term is normalized positive.
It extends the existing `prove` equivalence system from "proving equality" to "giving the result": `--int` answers
`(x^2-1)/(x-1) ≡ x+1`, while `--normalize` directly outputs `x + 1`.

Given two expressions, `trit prove --normalize "<lhs>" "<rhs>"` normalizes both sides and decides:

- The two normal-form term tables are exactly equal: `verdict = "equivalent"`, text output "equivalent", exit code `0`;
- Normal forms differ: `verdict = "different"`, text output "not equivalent" and a non-negative integer counterexample point, exit code `2`;
- Either side is `unknown`, or normal forms differ but bounded search finds no non-negative integer counterexample: `verdict = "unknown"`,
  exit code `1`, never emitting a `different` certificate that cannot be independently checked.

Mathematical basis: `Z[x…]` is a unique factorization domain; after cancelling integer content and polynomial GCD, the rational representation with positive leading denominator is unique;
different normal forms mean different rational functions, and the counterexample point in the certificate provides positive refutation verifiable by direct substitution.

## Examples

```bash
cargo run --release -p trit-cli -- prove --normalize "(x^2-1)/(x-1)"
# 规范形：x + 1

cargo run --release -p trit-cli -- prove --normalize "(x^2-y^2)/(x-y)"
# 规范形：x + y

cargo run --release -p trit-cli -- prove --normalize "(2*x+2)/(4*x+4)"
# 规范形：1/2

cargo run --release -p trit-cli -- prove --normalize "(x+1)/(x+2)"
# 规范形：(x + 1)/(x + 2)   （已互素）

cargo run --release -p trit-cli -- prove --normalize "(x^2-1)/(x-1)" "x+1"
# 左侧规范形：x + 1；右侧规范形：x + 1；判定：等价（退出 0）

cargo run --release -p trit-cli -- prove --normalize "x+1" "x+2"
# 判定：不等价（反例 x = 0, y = 0, z = 0：左 = 1，右 = 2；退出 2）
```

Constant fractions are output as `分子/分母`; results containing variables output `(分子)/(分母)` when the denominator is not `1`, guaranteeing they can be
re-parsed by the same input syntax. When the denominator is `1`, only the numerator is output.

## Algorithm

1. Parse the expression and check whether the term lower bound exceeds `--max-terms`; if so return `unknown` (exit code `1`,
   `reason.kind = "term-budget"`), without expanding.
2. Reduce the expression to `(num, den)` by rational arithmetic rules: common denominators for add/subtract, direct multiply/divide, powers expanded separately
   on numerator and denominator; any `Div` whose right numerator is identically zero returns `zero-denominator`.
3. Internally use `BTreeMap<Term, i128>` sparse polynomials for content reduction and polynomial long division, recursively extracting the primitive part by highest variable,
   then computing the multivariate GCD with a primitive pseudo-remainder sequence (primitive PRS).
4. Divide by `gcd(num, den)` (including integer content), make the denominator's leading coefficient positive; normalize a zero numerator to `0/1`.
5. In two-expression mode repeat 2–4 on both sides and compare normal-form term tables; when different, search non-negative integer lattice points for a counterexample (small grid first,
   then deterministic pseudo-random points), substitute into the original expressions on both sides, requiring both denominators nonzero and values unequal.
6. Output normal-form text or JSON. If integer intermediate coefficients overflow `i128`, return `unknown`
   (`reason.kind = "overflow"`), without silently degrading.

Implementation lives in `crates/trit-mdd/src/ratfunc.rs` (`simplify_rat` / `gcd_poly` / `RatFunc`);
single-expression wiring in `crates/trit-cli/src/prove/normalize.rs`, two-expression equivalence in
`crates/trit-cli/src/prove/normalize_equiv.rs`.

## JSON and certificates

### Single expression: `kind = "rational-normal-form"`

Top-level fields of `--format json`:

| Field | Meaning |
|---|---|
| `backend` | Fixed `"normalize"` |
| `verdict` | `"simplified"` or `"unknown"` |
| `statement.lhs` | Original expression |
| `statement.rhs` | Normalized text |
| `vars` | Variable names appearing in the original expression (in `x y z w u v p q` order) |
| `cancelled` | Whether cancellation occurred (numerator or denominator differs from the input rational) |
| `numerator` / `denominator` | Sparse term tables, keys are exponent vectors, values are decimal coefficient strings |
| `certificate` | `{"kind": "rational-normal-form", "vars": [...], "numerator": {...}, "denominator": {...}}` |
| `reason` | Present only for `unknown`: `kind` is `term-budget` / `zero-denominator` / `overflow` / `inexact` / `parse` |

### Two expressions: `kind = "rational-equivalence"`

`statement.lhs/rhs` are the two sides' **original expressions**; the following fields are stored redundantly at top level and inside `certificate`:

| Field | Meaning |
|---|---|
| `certificate.kind` | Fixed `"rational-equivalence"` |
| `certificate.equal` | Whether the two sides' normal-form term tables are exactly equal |
| `left_vars` / `right_vars` | Variable names appearing in each side's original expression |
| `left_cancelled` / `right_cancelled` | Whether cancellation occurred on each side |
| `left_text` / `right_text` | Display text of each side's normal form |
| `left_numerator` / `left_denominator` | Sparse term table of the left normal form's numerator/denominator |
| `right_numerator` / `right_denominator` | Sparse term table of the right normal form's numerator/denominator |
| `counterexample` | Only for `different`: `{kind:"integer-witness", point:{x,y,z}, lhs, rhs}`, the point is non-negative integers, `lhs/rhs` are the two sides' reduced rational values at that point |

`--cert FILE` writes a compact JSON certificate; `trit prove --check FILE` dispatches by certificate kind:

- `rational-normal-form`: recompute the normal form from `statement.lhs`, check `statement.rhs`, variable list, numerator/denominator term tables;
- `rational-equivalence`: recompute both normal forms from `statement.lhs/rhs`, check all `left_*`/`right_*` fields at top level and in `certificate`, plus consistency of `equal` and `verdict`; for `different` also substitute the counterexample point again,
  confirming both sides are defined, unequal, and recorded values match verbatim; for `equivalent`, reject outright if a counterexample is present.

Any mismatch exits `1` with a reason; `--check` accepts valid `equivalent` and `different`.

## Independent Lean checking

### Normal form `rational-normal-form`

`lean/TritFormal/ProveCert.lean`'s `parseNormalize` / `verifyNormalize` +
`lean/scripts/normalize_vectors.lean` parse only `statement.lhs/rhs`, the variable lists at top level and in
`certificate`, and the two sparse term tables from the certificate text, re-expand both sides with their own polynomial engine, and verify:

- Top-level `vars` matches `certificate.vars`, only `x/y/z` allowed, no duplicates, at most 3;
- Exponent vector slots are fixed: `x=0 / y=1 / z=2`; `vars` registers only variable names that actually appear, not reordered by list position;
- Top-level `numerator/denominator` match the two tables inside `certificate` item by item, denominator nonzero;
- `lhs * den = num * lhs.den`, `rhs * den = num * rhs.den`, `lhs.num * rhs.den = rhs.num * lhs.den`.

### Equivalence `rational-equivalence`

`lean/TritFormal/EquivCert.lean` + `lean/scripts/equiv_vectors.lean` independently parse equivalence certificates:

- Check the repeated `left_*`/`right_*` fields at top level and inside `certificate`, and consistency of `equal` with `verdict`;
- Verify for each side that the original expression equals the normal-form term table, and that the parsed normal-form text also equals the same rational;
- `equivalent`: Lean checks the two normal-form term tables match item by item (i.e. both expressions equal the same rational), gate in `scripts/prove_align.py`;
- `different`: Lean checks the two normal-form term tables differ, and substitutes the certificate's non-negative integer counterexample point into both original expressions itself to recompute, checking denominators nonzero, recorded values verbatim, and that the two sides are indeed unequal (gate: `scripts/prove_align.py`).

### Cross-checking and negative injection

`scripts/prove_align.py` currently writes 8 normal-form certificates (including sparse variable `z+1`, `(z^2-y^2)/(z-y)`) and
13 equivalence certificates (7 equivalent with cancellation/integer content/further cancellation/sparse variables, 6 non-equivalent including `x*(x-1)*(x-2)` counterexample at
`x=3`, sparse `z+1` vs `y+1`, and a denominator counterexample), reduces certificates to normal form and compares verbatim with Lean output. Negative injection uses 6
tampered certificates: normal-form term-table coefficients, normal-form right-side text, sparse variable slot (moving the z slot to the y slot), equivalence term table,
equivalence counterexample recorded values, changing an equivalent certificate to non-equivalent — Lean must reject all of them. **Boundary**: the Lean anchor verifies normalization
equalities, equivalence evidence and counterexamples; it does not implement polynomial GCD; minimality is still guaranteed by Rust `--check` recomputing the normal form from the original expression.

## Boundaries

- `--normalize` accepts one or two expressions; conflicts with `--gf2` / `--gf3` / `--int` / `--mod-n` /
  `--witness` / `--check` / `--manifest` / `--cert-digest`.
- Counterexample search for two-expression `different` is bounded to non-negative integer points; if bounded search finds no counterexample,
  the verdict is `unknown` (`reason.kind = "no-counterexample"`) rather than a forged certificate.
- Not the same as `trit simplify`: that is ternary Boolean logic simplification, not polynomials or rational functions.
- The verdict only covers exact expansion over `Z`; when `i128` can't hold it, explicitly report `unknown`, never substituting a modular verdict for the normal form.