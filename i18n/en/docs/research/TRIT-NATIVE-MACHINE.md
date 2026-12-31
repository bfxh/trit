# NTVM-1: Native Ternary Vector Machine

Status: `[A]` native execution model, `step`/`runFuel`/fault semantics and tryte codec closed in Lean,
Rust golden vectors auto-aligned by `decide`; `[B]` local VM-vs-VM readings (2026-12-22);
`[D]` the host is still a binary CPU, and the directly compiled Rust scalar reference is still faster.

## Problem and scope

The subjects of [`TRIT-CPU.md`](TRIT-CPU.md) and [`TRIT-PACKED-F3.md`](TRIT-PACKED-F3.md) are both
**how to simulate ternary on a binary CPU**: bit planes, table lookup, packed representations. This round changes the subject: first make ternary a first-class value in the instruction set, then ask whether it has a real advantage over a "boolean dual-rail VM at the same abstraction level".

Specification of NTVM-1 (Native Ternary Vector Machine):

- 81 lanes (`3^4`) per row, balanced ternary `{-1, 0, +1}` stored in two `u128` bit planes
  `(pos, neg)`; `Neg = -1 / False`, `Zero = 0 / Unknown`, `Pos = +1 / True`.
- 9 vector registers (`3^2`), 243 words of data memory (`3^5`), at most 243 instructions per program.
- Native instructions: K3 `AND / OR / XOR / NEG`, F₃ `ADD3 / MUL3`, cross-81-lane
  `DOT3 / SUM3` reductions, `BR3` selecting by scalar flag three ways. The same `NEG` is both K3 NOT and
  balanced ternary negation.
- Encoding is 5-trit tryte (range `0..242`, 1.6 bit/trit); normal instructions are 2 bytes
  `code = opcode + 27 * arg`, split into two trytes, `BR3` is 4 bytes. All operands
  get canonical checks; illegal tryte, out-of-range register/address/jump, missing `HALT`, fuel exhaustion all
  fail-closed.

This is not newly invented math, but compressing the repo's existing ternary semantics (K3, F₃ add/mul, weighted dot product) into
a minimal executable model; `crates/trit-machines/src/native.rs` is the entry,
`lean/TritFormal/NativeMachine.lean` is its formal model.

## Implementation and formalization

- `crates/trit-machines/src/native/word.rs`: scalar `Trit` truth tables, `TritWord` 81-lane
  bit-plane ALU, `sum3 / dot3` two-plane `count_ones()` implementation, slice/encoding bridges.
- `crates/trit-machines/src/native/asm.rs`: `Op`, `AsmError`, tryte `encode / decode`
  and strict canonical checks.
- `crates/trit-machines/src/native/machine.rs`: `Machine` state, `run(program, fuel)`
  returns `RunReport`, out-of-bounds/missing halt/insufficient fuel return `Fault`.
- `crates/trit-machines/src/native/text.rs`: line-by-line text assembler/disassembler, supports `#` comments,
  label forward/backward references (`name:`), `r0..r8`, `[0]..[242]`, `N/Z/P` and `-1/0/+1` plus
  `NEG/ZERO/POS` aliases; disassembly outputs canonical numeric targets, ensuring well-formed programs reassemble.
- `crates/trit-machines/src/native_cli.rs` and `src/main.rs`: `trit-machines native`
  subcommand, provides `asm FILE` (JSON: `instructions/bytes/hex`), `disasm HEX` and
  `run FILE [--fuel N] [--mem ADDR=NZP]` (JSON: steps/flag/registers/nonzero memory).
  `crates/trit-machines/examples/native/*.tvm` provides four examples: `dot3`, `br3`, `loop_fuel`,
  `k3_demo`.
- `crates/trit-machines/src/native/tests.rs` and `native/tests/tool_tests.rs`: 14 unit
  tests covering scalar truth tables against `trit_core::value::Ternary`, 64 groups of random 81-lane lane-by-lane comparison,
  all instruction encoding round-trips, invalid input rejection, end-to-end run of encoded programs, `BR3` three target branches,
  fail-closed faults, plus text assembly/disassembly round-trip, labels and aliases, line-number errors and example consistency;
  `tests/native_cli.rs` has 3 more CLI integration tests.
- `lean/TritFormal/NativeMachine.lean`: independently models `Trit` and `Word n`, proves
  `neg_eq_notK`, `neg_involutive`, `add3_assoc / comm / zero / neg`,
  `mul3_add3_distrib_left`, `toD_add3 / mul3`, `wordDot_eq_weighted`,
  `wordDot_compress`, `dotProgram_correct`; the core theorem `native_dot_separation`
  connects one native `DOT3` to the weighted binary query lower bounds of [`TRIT-LINEAR.md`](TRIT-LINEAR.md)
  (adaptive `n+1`, fixed `2n`): one native instruction does one dot product, a bit-query-only adversary needs more.
  State semantics completed with `Fault` (`pcOutOfBounds` / `stepLimit`), `Status`
  (`running` / `halted` / `faulted`), `step`, `runFuel` and fuel-exhausting `run`, and proves
  `runFuel_done / runFuel_add`, `step_loop / runFuel_loop / loop_fuel_exhausted`,
  `aluProgram_correct` (`ADD3`/`MUL3`/`SUM3`/`DOT3`), `logicProgram_correct`
  (`NEG`/`BAND`/`BOR`/`BXOR`/`STORE`), `sumProgram_correct`, `br3Program_correct`
  (three branches) and `br3OutOfBoundsProgram_faults`.
- `lean/TritFormal/NativeCodec.lean`: canonical 5-trit tryte codec model
  `encodeOp / encodeProg / decode`, proves `decode_encode`, `decode_rejects_invalid_tryte`
  and `decode_encode_and_valid` with validity conclusions:
  rejects illegal trytes `< 0` or `≥ 243`, illegal opcode/field, truncation and programs over 243 instructions.
- `crates/trit-machines/examples/native_vectors.rs` and
  `lean/TritFormal/NativeVectors.lean`: Rust generates all instruction bytes, codec round-trips and
  `DOT3`/`SUM3`/ALU/logic/`BR3`/loop fuel/PC out-of-bounds golden vectors; Lean side recomputes each by `decide`,
  `scripts/native_lean_align.py` checks generated files verbatim, preventing semantic drift between sides.
- `crates/trit-machines/benches/native.rs`: dependency-free `harness = false` benchmark, asserts same input
  same output first, then times.

## Results: native VM vs boolean dual-rail VM

Environment: Linux cloud host, AMD EPYC 9Y24 (2 vCPU), rustc 1.100.1, release default optimization, not core-pinned;
`ROUNDS = 2048`, each round pre-clones state outside timing, timing includes only VM execution and output reading, each 5 samples median;
table is median readings of 5 consecutive independent processes (parentheses are cross-process range).

Two workloads:

1. **`k3_chain`**: 24 rounds of K3 `XOR / AND / OR / NEG` chain on 81-lane input.
   Native program 101 instructions, 202 bytes; boolean dual-rail VM expands each ternary instruction to 2–7 boolean instructions,
   321 steps, 1284 bytes at fixed 4 bytes/instruction. Both outputs equal the scalar reference lane by lane.
2. **`golay_syndrome`**: 35-row weighted syndrome of ternary Golay `[11,6,5]`, one
   81-lane `DOT3` per row (77 valid lanes, tail zero-padded). Native 141 instructions, 282 bytes;
   boolean dual-rail 666 steps, 2664 bytes. Both outputs equal the independent scalar reference item by item.

| Workload | native steps / bytes | boolean VM steps / bytes | native ns | boolean VM ns | scalar ns | native / boolean | native / scalar |
|---|---:|---:|---:|---:|---:|---:|---:|
| `k3_chain` | 101 / 202 | 321 / 1284 | ~400 | ~700 | ~164 | **1.76×** (1.69–1.92×) | ~0.41× |
| `golay_syndrome` | 141 / 282 | 666 / 2664 | ~924 | ~1664 | ~458 | **1.80×** (1.79–1.81×) | ~0.49× |

Reading:

- **At the same abstraction level of "VM interpreted execution", native ternary instructions are a positive gain**: instruction count 3.2× / 4.7× fewer,
  code bytes 6.4× / 9.4× fewer, wall clock about 1.8× faster (k3 1.76×, Golay 1.80×). The reason is that one `DOT3`
  instruction replaces 13 boolean VM instructions (masks, two-plane and/or, two `popcount`s, immediate construction), and K3's
  `XOR` also compresses 7 two-rail boolean instructions into one; synchronous fetch/dispatch and program bytes drop about 2–3×.
- **But the native VM is still slower than the directly compiled Rust scalar reference (0.41× / 0.49×)**: the scalar reference has no interpreter
  fetch, operand decode and per-instruction branch, and LLVM can unroll/vectorize the fixed-length 81-lane loop.
  This is the host implementation's boundary, not ternary semantics'; this round did not build JIT/AOT compilation to a binary host,
  nor write "VM-vs-VM ~1.8×" as "beats all binary implementations".
- The timing convention was corrected once: the first benchmark ran the `Machine` / `BoolVm` body directly during the correctness assertion, then
  `clone`d this dirty state already stopped at `HALT`, measuring only `clone` and halt return; both rows
  falsely landed at 83–94 ns. Now the base state stays at `pc = 0`, correctness runs on a clone, timing pre-clones
  2048 clean states outside timing and counts execution only, `black_box` reads the full memory and does an output checksum; the table above is the corrected readings.

## How to reproduce

```bash
cargo test --locked -p trit-machines
cargo test --locked -p trit-machines --test native_cli
cargo run --locked -p trit-machines -- native asm crates/trit-machines/examples/native/dot3.tvm
cargo run --locked -p trit-machines -- native run crates/trit-machines/examples/native/dot3.tvm --mem 0=P --mem 1=P
cargo run --locked -p trit-machines -- native disasm 00001b013f090d00
cargo bench --locked -p trit-machines --bench native
python3 scripts/native_lean_align.py
cd lean && lake build
```

The benchmark first asserts native output == scalar reference == boolean dual-rail VM output, panicking on any mismatch; the table's steps /
bytes / ns / ratios are all printed by the program.

## Boundaries and unproven column

- `[B]` only two workload readings on this one Linux cloud host and this rustc version, not core-pinned, not re-measured across machines,
  no extrapolation to all ternary workloads or all binary VMs.
- The boolean dual-rail baseline is the interpreted `BoolVm` inside the benchmark file (implements only the 10 opcodes used by the benchmark, code bytes
  estimated at fixed 4 bytes/instruction), not an optimized JIT or real hardware; what is compared is "ternary instructions vs two-rail boolean instructions
  in the same interpreter loop", not "NTVM-1 vs optimal binary systems".
- The native VM's `run` still decodes per instruction and bounds-checks; no superinstruction, JIT, SIMD packing
  81 lanes into AVX-512, or static verification removing runtime checks, so against the directly compiled Rust scalar reference
  it is still negative. Future AOT/JIT needs a separate same-input same-output benchmark, cannot pass off this round's VM numbers.
- Lean covers machine small-step/fuel semantics, explicit faults, `SUM3`/`ADD3`/`MUL3`/`BR3` programs and canonical
  tryte codec positive/negative properties, and uses Rust-generated golden vectors checked by `decide`; but between Lean `Word n`
  and Rust `TritWord` bit-plane implementation there is no bit-level refinement theorem, still guaranteed by Rust unit tests, 64 random groups
  lane-by-lane comparison and the benchmark's full-output assertion.
- Text assembler/disassembler (`text.rs`) and CLI remain outside the Lean theorem model: they are included in `.github/lean-scope.txt` proof domain
  as format and IO layers of the core instruction set/codec; changes must trigger full Lean verification,
  native golden vector alignment and Rust tests; Lean proofs cover machine semantics and the binary tryte layer, not full correctness of text syntax
  or command-line I/O.
- Golden vectors cover only finitely many programs and inputs; `decide` aligns generated concrete vectors, not a complete equivalence proof for arbitrary
  programs or arbitrary 81-lane inputs.
- 81 is a multiple of 3, uniform `splat(t).sum3()` is always `Zero`; benchmarks and tests need non-uniform inputs to construct
  flags, do not mistake this math fact for an implementation bug.