# trit-tensor: turning "new records" in matrix multiplication into verifiable certificates

`publish = false`, not part of the stable API.

A bilinear matrix multiplication scheme is `(m, n, k)` plus some rank-1 terms:

```text
α_s = ⟨u_s, A⟩ · ⟨v_s, B⟩        （一次标量乘）
C  += α_s · w_s
```

The scheme holds iff for all sextuples `(i1, j1, j2, l2, i3, l3)`,
`Σ_s u_s[i1,j1] · v_s[j2,l2] · w_s[i3,l3] == δ(i1, i3)·δ(j1, j2)·δ(l2, l3)` (`m·n·k` diagonal entries are 1,
the remaining `m²·n²·k² − m·n·k` cross entries are 0). This crate does exactly one thing: turn a claim into "each Brent equation holds exactly / does not hold",
and also reports rank, addition count, coefficient bit width, and recursive exponent.

## Why not floating point

The verdict has only two states. A `1e-12` tolerance turns "one coefficient wrong" into "approximately holds", so everything is `i128`
rationals, reduced each step, and overflow is an error. Better to refuse than approximate.

## Usage

```bash
cargo run -p trit-tensor -- verify crates/trit-tensor/schemes/strassen_2x2x2.json
cargo run -p trit-tensor -- verify <方案.json> --json
cargo run -p trit-tensor -- scan <目录>
cargo run -p trit-tensor -- self-check
```

`scan` recursively walks the whole directory tree, auto-detects dense/sparse formats, verifies each, and sorts by ratio (`rank ÷ m·n·k`)
from cheapest to most expensive; if any one fails verification, exit code is 1. The `matmul-explicit-schemes` directory repo's `r07/`
29 schemes all pass; best ratio 0.585795 (`11×25×32`, rank 5155, exponent 2.655499).

Current `self-check` readings (reproducible):

```text
Strassen 2×2×2：rank 7（0.875000，指数 2.807355）；加 18（线性 10 + 输出 8）；系数 ≤1 bit；8/8 三元组
朴素 2×2×2：    rank 8（1.000000，指数 3.000000）；加 4（线性 0 + 输出 4）；系数 ≤1 bit；8/8 三元组
2 级张量积：    rank 49（4×4×4，0.765625，指数 2.807355）；64/64 三元组
3 级张量积：    rank 343（8×8×8，0.669922，指数 2.807355）；512/512 三元组
```

7 multiplications and 18 additions match the literature Strassen count; with each tensor-product level, the exponent is unchanged and the ratio shrinks by `n³`.

## Data format

```json
{
  "name": "Strassen 1969",
  "m": 2, "n": 2, "k": 2,
  "terms": [
    { "u": [1, 0, 0, 1], "v": [1, 0, 0, 1], "w": [1, 0, 0, 1] }
  ]
}
```

- `u` is `m×n`, `v` is `n×k`, `w` is `m×k`, all flattened row-major.
- Coefficients accept only integers and `"a/b"` strings; decimals are rejected (a float literal has already lost precision when parsed).
- Dimension limit 64, term count limit 8192 (high records in the directory reach 5000+ terms; measured 5155 terms verified in 1.2 s),
  verification budget `三元组数 × 项数 ≤ 1e8`. Over budget is an error, not a silent downgrade.
- Output is a JSON certificate: `ok`, `rank`, `checked/total`, `additions` (split into linear/output),
  `max_coeff_bits`, `ratio`, `exponent`, `first_bad`. On failure `first_bad` gives the first
  failing triple and its actual value.

## Addition accounting

- `linear_adds`: additions to form `⟨u, A⟩`, `⟨v, B⟩` per term, `nnz − 1`.
- `output_adds`: additions accumulating terms into each output, `Σ nnz(w) − 有项的输出个数`.
- `additions`: sum of the two. Strassen on `2×2×2` is 18, naive is 4 (one addition per output).

## Boundaries

- Only verifies a **given** scheme; does not search for new schemes or act as a recursive multiplication engine.
- `trit-gpu`'s ternary matmul is a runtime kernel; this is "scheme proof", no shared code.
- Do not use it to disprove rank lower bounds: this crate can only say "this decomposition fails", not "no smaller decomposition exists".

## Gates

```bash
cargo test -p trit-tensor
cargo clippy -p trit-tensor --all-targets --locked -- -D warnings
cargo fmt -p trit-tensor
```