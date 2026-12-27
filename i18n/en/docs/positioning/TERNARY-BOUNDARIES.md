# Ternary boundaries: four classes of questions must not be conflated

> Rule source: the classification table (A/B/C/D) given by the user on 2026-10-23.
> Scope: any statement about "ternary advantage / binary cost / ecosystem issues" in README, DESIGN, review comments, roadmaps, issues, or release notes. **Classify conclusions first; unclassified statements are not conclusions.**

## Four classes

| ID | Class | What it is | Where it lands in this library / machine | Attribution rule |
|---|---|---|---|---|
| **A** | Native ternary advantage | Three-state values are atomic trits; balanced ternary negatives need no separate sign bit; native three-valued devices remove one layer of multi-valued emulation | `Ternary` is a distinct value type; `TriBit` dual rails provide 64-way bit parallelism; `TriVec` can take over binary bit planes with zero copy | Only a concrete mechanism in the **value model / representation / device** counts as A. Software runs on binary hardware, so "native" does not mean "free" |
| **B** | Tax of emulating three states on binary | Manual packing/unpacking into 2 bits; translating float fractions + thresholds into states; byte alignment eats ternary density; serialization requires conversion | 1 trit physically takes 2 bits; `unknowns` plane; JSON / text ↔ bit-plane conversion; CLI truth-table expansion | This is the cost of the **host platform and implementation choices**, not a defect of ternary itself, and cannot be charged to A |
| **C** | Binary ecosystem path-dependence pile-up | State scattered across enums / strings; side-channel logs; boolean + error code flattening "unknown"; separate ledgers and state writes | Two state systems `Ternary` and `B4`; `X` written as `x` or `false` in logs / CSV; CLI exit codes; docs maintained in two places | This is **historical ecosystem and weak constraints**, neither a binary property nor a ternary advantage |
| **D** | Radix-independent complexity | Evidence propagation, conflict resolution, pending-queue governance, distributed consistency, concurrency, error recovery, business logic | BDD/SAT budgets, ATPG, `trit verify`, Verilog hierarchy flattening, timing / mapping | **Every radix pays it**; it counts on neither side |

## Hard rules

1. Label every conclusion first: `[A]` / `[B]` / `[C]` / `[D]`; unlabeled statements are not conclusions.
2. B/C are not evidence that "ternary is bad"; A must not dress up B/C/D phenomena as "native advantage".
3. When saying "native", give representation-level facts: how many bits, how many voltage/current states, whether an extra encoding pass is needed.
   Writing only "uses the trit type" does not count.
4. Group roadmaps by A/B/C/D; list cross-class migrations separately (e.g. "converge class-C logs into a class-A value model").
5. Review comments follow the same rule: when pointing out class-B overhead, state whether it is this library's choice; when pointing out class-C issues,
do not attribute them to binary or ternary.
6. **Every comparison must also give a binary baseline**: performance needs same-machine f32/f64 (or 1-bit binary) readings;
   accuracy needs a binary upper bound for the same bit budget; **no baseline means no conclusion**. Ternary may claim "faster/more accurate" only in these two cases:
   (1) compared with binary at the same byte budget; (2) explicitly state whether the saving is **bandwidth/storage** or **instruction count** — the two must not be mixed.
`trit-dot bench` / `trit-gpu bench` / `trit-float stats` all output baseline fields together.
7. **Stress tests**: for integer/bit-operation conclusions such as bit parallelism, codecs, and float boundaries, include invariant tests across word boundaries, extreme vectors
   (all +1 / all -1 / single point / alternating), and large-scale random tests; small examples alone do not count as verification.

## What this library is / is not

- **Is**: three-valued **logic** (K3 / Ł3 / B3), opt-in Belnap four-valued; logical equivalence, SAT/BDD, quantification, netlists,
  ATPG, timing, mapping.
- **Is not**: a balanced ternary **integer** library. On the stable API surface there is no balanced ternary integer type (no ±1 value type as a public type,
  no sign bit, carry/borrow, or integer multiply-add API); `X` cannot be treated as `-1`.
  Note: the **experimental layer** does have balanced ternary encoding and floating point — `crates/trit-codec/src/balanced.rs` provides
  `encode` / `decode` / `range` (full i64 range in 41 trits) and `crates/trit-float` has `TritFloat`
  (`value = mantissa · 3^exponent`); both set `publish = false` and do not enter the stable API.
  For terminology across the three layers (three-valued logic / ternary weights / balanced ternary), see [../specs/TERMINOLOGY.md](../../../../docs/specs/TERMINOLOGY.md).
- **Does not do**: native three-valued device simulation (the hardware part of class A). It is only an external premise and cannot be used to prove this library's performance.

## Classified examples

- `Ternary::{False, Unknown, True}` is **A**: three states are atomic values, not `(bool, err)`.
- `TriState::{Low, High, HighZ}` is **electrical** three-state, separate from logical `X`; `Z` only participates in bus resolution
  and does not enter logic algebra. `TernaryTopology` uses the `False < Unknown < True` lattice order for path reachability.
- Dual rails `(ones, unknowns)` taking 2 bits per trit is **B**: for bit parallelism on binary hardware.
- Lazy allocation of `unknowns: Option<Vec<u64>>` and zero-copy `from_binary` are **tax reductions** for B;
  they do not change the fact of "2 bits/trit".
- `is_true` / `is_false` both returning `false` for `X` is a semantic choice of **A**;
  writing `X` as `false` in logs is **C**.
- BDD node budgets, SAT clause counts, ATPG search budgets, and Verilog hierarchy flattening are **D**.
- "Three-valued state scattered across enums / strings / two ledgers" is **C**; treating it as "the essence of binary" is wrong attribution.