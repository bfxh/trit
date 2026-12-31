# trit-float: balanced ternary floating point (experimental layer)

`publish = false`. Representation: `value = mantissa · 3^exponent`, mantissa is a balanced ternary integer,
normalized top digit `±1`, significant digits ≤ `precision`.

This crate now answers three questions: **how to round, what range/precision buys at the same bit count, and whether it is worth using**.
Every number can be reproduced with `trit-float stats|range|rounding`.

## Rounding

| Mode | Tie handling |
|---|---|
| `RoundMode::HalfAway` (default) | Away from zero, take the larger magnitude |
| `RoundMode::HalfEven` | Take even mantissa (matches IEEE ties-to-even) |

Measured (`trit-float rounding`, tie samples = midpoints between adjacent representable values):

| Precision p | HalfAway tie bias | HalfEven tie bias | Tie samples |
|---:|---:|---:|---:|
| 4 | **+0.60%** | **−0.52%** | 720 |
| 8 | +0.006% | −0.002% | 59,040 |
| 12 | ≈0 | ≈0 | 4,782,960 |

The conclusion must be stated backwards: **"odd base + symmetric rounding ⇒ expected error zero" did not reproduce under this repo's sampling**.
HalfEven does not crush the bias to 0; it **flips its sign at a similar magnitude**; what really makes it vanish is precision itself
(at p=12 both are within floating-point noise). Record this as unverified, not a selling point.

## Same bit count: trading range for precision

`Format { precision, exponent_digits, taper }`. The exponent is balanced ternary in `E` digits;
the exponent's own range is `3^±((3^E−1)/2)`—growing **exponentially** in `E`, much faster than binary `2^±(2^E)`.
The cost is mantissa digits squeezed. Three allocation policies (under a 32-bit budget):

| Format | log10 dynamic range | Decimal significant digits |
|---|---:|---:|
| IEEE single (23 mantissa + 8 exponent) | 83.4 | 6.92 |
| Ternary · matched mantissa digits (p=15, E=4) | 45.0 | 6.68 |
| Ternary · matched exponent bits (p=13, E=6) | **353.2** | **5.73** |
| Ternary · range first (p=9, E=10) | 28177 | 3.82 |

![Dynamic range](../../docs/assets/float-range.svg)

![Precision](../../docs/assets/float-precision.svg)

How to read:

- **Dynamic range really can be traded wider**: at 32 bits with matched exponent bits, range is **4.2 orders of magnitude** wider than IEEE single;
  at 16 bits with matched mantissa digits, range is **3 orders of magnitude** wider than half (10^15 vs 10^12).
- **But it is never free**: at 32 bits with matched exponent bits, significant digits drop from 6.92 to 5.73 (about **15×** error);
  widening further means cutting more mantissa (range-first leaves only 3.82 digits).
- **The old conclusion "3× worse precision at same bits" stands**: that is the mantissa-aligned comparison (`3^{1-p}` vs `2^{-B}`),
  a separate ledger from the range/precision trade here; do not conflate them.
- **Tapered precision (`taper`) is just a knob, not Takum**: it makes precision decrease with `|指数|` (covered by unit tests),
  but real Takum needs **tapered exponent encoding**, not done here. The range table omits a taper row to avoid passing it off as Takum.

## Run

```bash
cargo run -p trit-float -- stats      # 同尾数位：三值 vs 二进制的误差上界
cargo run -p trit-float -- range      # 同比特：范围/精度交换（16/32/64）
cargo run -p trit-float -- rounding   # 平局处理的方向偏差
cargo test -p trit-float              # 18 个单测（含 Format 溢出/下溢/锥形）
```

## Boundaries

- Exponent range grows with `3^E`; many settings are physically meaningless (e.g. 64-bit "range first" reaching astronomical magnitudes of 10^10);
  real formats constrain the exponent; the extreme rows in this table only illustrate the trade-off curve.
- No subnormals, NaN/Inf, or rounding flags; `Format::quantize` overflow returns `None`,
  underflow returns 0.
- Arithmetic (`+`/`*`) still uses the default `HalfAway`; rounding mode currently affects only **construction**, not operation results.