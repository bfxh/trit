# Terminology: which layer "ternary" refers to

> Audience: people reading or writing repository docs. This file gives the **single vocabulary list** to stop a long-standing confusion: "ternary" refers to at least three different things in this repository, and docs have mixed them for a long time, leaving readers unsure which one is meant.
> Attribution coordinates (A/B/C/D) are in [TERNARY-BOUNDARIES.md](../../../../docs/positioning/TERNARY-BOUNDARIES.md); they are orthogonal to this file.

## 1. Three layers, each with its own term

| Layer | Only term | What it means | Where it lives in this repo | Key fact |
|---|---|---|---|---|
| **L-logic** | **Three-valued logic** | Value-domain semantics: `{False, Unknown, True}` and its algebras (K3 / Ł3 / B3, opt-in Belnap four-valued) | `trit-core` (stable API), `trit-eval` / `trit-sat` / `trit-bdd` / `trit-policy` | `Unknown` is a first-class value, not `(bool, err)`; this is the **primary positioning** of the main library |
| **L-weights** | **Ternary weights** | Quantized weights in training and inference: each weight takes one of `{-1, 0, +1}` | `trit-learn` / `trit-train` (stable API), `trit-net` / `trit-attn` / `trit-dot` / `trit-ops` / `trit-gpu` (experimental layer) | The benefit metric is **bandwidth and multiplication**: 0.2 B/parameter, `x·{-1,0,+1}` degenerates to add/subtract |
| **L-numeral** | **Balanced ternary** | Numeral system and encoding: digits `{-1,0,+1}`, powers of `3`, integer ↔ text, ternary floating point | `trit-codec::balanced` (integer codec), `trit-float` (floating point), both experimental; `other-languages/go/` is the reference implementation | The full i64 range needs 41 trits (`(3^41-1)/2 ≈ 1.82e19`); for the same bit storage, the ternary float error bound is about 3× binary |

- The literal shared by all three layers is `{-1, 0, +1}`, **but its meaning is completely different in each layer**: one is a truth value, one is a weight, and one is a digit.
  Mixing them leads directly to wrong conclusions (for example, treating "balanced ternary negative numbers do not need a sign bit" as a property of three-valued logic).
- How the three layers relate to the main positioning: **the main library is positioned as a three-valued logic foundation** ([DESIGN.md](../../../../docs/positioning/DESIGN.md) §1).
  Ternary weights are the quantization contract of the learning library; balanced ternary numeration is an **experimental-layer** capability and does not enter the stable API.
  Therefore, "this library is not a balanced ternary integer library" is true only on the **stable-API surface** — see §3.

## 2. Vocabulary rules

1. A bare "ternary" means the **umbrella term**; immediately qualify it to one layer in the same paragraph ("three-valued logic", "ternary weights", "balanced ternary").
2. Titles and promotional lines (README top screen, GitHub description, crate description) must name the layer explicitly, e.g.
   "three-valued logic + ternary weights", not just "ternary".
3. When saying "native" or "free", give the **representation-level fact**: how many bits, how many voltage levels, whether an extra encoding pass is needed
   ([TERNARY-BOUNDARIES.md](../../../../docs/positioning/TERNARY-BOUNDARIES.md) §hard rule 3).
4. Cross-layer migration must name the direction explicitly, e.g. "converge a class-C log into a class-A value model".
5. Performance numbers must state their layer: `trit-dot bench` numbers belong to the **ternary weights** layer, `trit-codec pack` size belongs to the **balanced ternary** layer; neither may be cited as evidence for the other.

## 3. Verified boundary facts (read before rewriting boundary docs)

- [TERNARY-BOUNDARIES.md](../../../../docs/positioning/TERNARY-BOUNDARIES.md) §"What this library is / is not" says:
  "**Not**: a balanced ternary **integer** library. No ±1, sign bit, carry/borrow, integer multiply-add, or decimal integer conversion API."
- Measured in the code: `crates/trit-codec/src/balanced.rs` provides `encode(i64) -> String`, `decode(&str) -> i64`, and
  `range(n) -> i128` (file lines 9 / 40 / 72), which is **text encoding/decoding of balanced ternary integers**;
  line 24 of `crates/trit-float/src/lib.rs` defines `TritFloat { mantissa: i128, exponent: i32, precision }`.
- Both `Cargo.toml` files set `publish = false` (experimental layer, not on crates.io and not part of the stable API).
- Therefore the accurate wording is: the **stable-API surface** has no balanced ternary integer type (no integer multiply-add, no ±1 value type as a public
  type); balanced ternary exists only as an **experimental-layer encoding and floating-point representation**. When writing "this library is not a balanced ternary integer library",
  include the qualifier "on the stable-API surface", otherwise it conflicts with the experimental-layer implementation.

## 4. Relationship to A/B/C/D

- L-logic / L-weights / L-numeral are **objects of discussion**; A/B/C/D are **attribution coordinates** (native advantage / emulation tax / ecosystem path dependence /
  radix-independent complexity). For any phenomenon, fix the layer first, then classify:
  "two rails occupy 2 bits per trit" is L-logic + `[B]`; "ternary float has 3× the error at the same bit width" is L-numeral + the cost side of `[A]`.
- Assigning A/B/C/D without first fixing the layer skips the premise and jumps to a conclusion — this was the main source of contradictions between docs in the past.

## 5. Unverified items

- There is no machine-readable annotation format across the three layers; this file relies on review: no gate exists, so readers must check §2 themselves.
- Sources for the 0.2 B/parameter and GMAC/s readings in the **ternary weights** layer are in the charts in [README.md](../../../../README.md) and
  the result directories under `docs/results/`; this file does not copy the numbers again, to avoid two drifting copies.