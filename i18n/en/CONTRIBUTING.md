# Contributing Guide

Thank you for contributing to the ternary logic analyzer.

## Development Environment

- Rust 1.101 or newer (stable; MSRV tracks the latest stable, currently 1.101)
- `cargo fmt` and `cargo clippy` components

```bash
rustup component add rustfmt clippy
```

## Gates Required Before Committing

```bash
cargo fmt --all -- --check
cargo clippy --workspace --all-targets -- -D warnings
cargo test --workspace
python scripts/hazard_gate.py   # concurrency/memory hazard gate (policy: docs/security/HAZARD-POLICY.md)
```

Commit only after every gate command above exits with code 0; concurrency and memory gates are in `scripts/hazard_gate.py`.

Full check matrix and how to run it locally:

| Check | Verdict | Self-proof |
|---|---|---|
| `module budget` (`python scripts/module_budget.py`) | A single file stays within 800 lines; over-budget files must be registered and the ledger may only shrink | `--self-test` 10 cases (including four failure modes) |
| `publish graph` (`python scripts/publish_graph.py`) | No crate may depend on a crate with `publish = false`; publishable crates must have all required fields | `--self-test` 5 cases (2 positive + 3 negative) |
| `hazard gate` (`python scripts/hazard_gate.py`) | Concurrency/memory hazards are classified in three tiers per docs/security/HAZARD-POLICY.md: unlisted high-risk usage is always red; exceptions must carry a design rationale and SAFETY invariants | `--self-test` (5 negative cases + needle/char self-reference + inline-test exemption + two positive cases) |
| `mutation` (`python scripts/mutation_check.py --pkg <crate>`) | Mutations in changed crates must be caught | Full run weekly |
| `lean proof triple` (`python scripts/lean_proof_triple.py`) | Every new Lean proof module must register three distinct theorems — positive, negative, and hardened (`-- @proof-triple`); missing any one is red; the historical-module baseline may only shrink, and adding a theorem to a historical file also requires completing the triple | `--self-test` 8 cases (positive + missing/fake/alias/nonexistent-target negative cases + baseline exemption) |
| mutation preflight | Anchors use forward slashes, are unique, and do not live in test code | Reports all problems before running tests |
| `stress` (`cargo test -p trit-core --release --test stress`, etc.) | Extreme vectors / cross-word boundaries / 100k-scale payload invariants | release mode |
| Platform surface | Linux / Windows / macOS fmt+clippy+test, MSRV 1.101, rustdoc `-D warnings`, package, wasm, action self-test | CI |

## Code Conventions

- Public APIs need doc comments (`#![deny(missing_docs)]`).
- Semantics-related code must state which semantics it uses (Kleene / Łukasiewicz / Bochvar).
  **The three semantics handle `X` differently; their rules must not be mixed**:
  - K3 / Ł3 `∧` and `∨` are lattice min/max, with `X` as the middle element;
  - In B3, `X` is the poison value and absorbs everything; **absorption and distributivity both fail**;
  - In Ł3, `X ⊕ X = 1`, `X ⊗ X = 0`, and `X ⇒ X = 1`;
  - **The law of contradiction `a ∧ ¬a = 0` fails in all three semantics** (when `a = X`, `X ∧ X = X`).
- Changes to the bit-parallel implementation (`crates/trit-core/src/bits.rs`) are checked by property tests to match scalar semantics bit by bit (see `crates/trit-eval/tests/properties.rs`).
- Changes to simplification rules must verify that **semantics are preserved** (`simplify_preserves_semantics`).
- **Lean proof triple is mandatory**: from now on, any Lean module claiming "no problem" must provide
  (1) a positive safety/correctness theorem; (2) a negative counterexample (removing the precondition or guard really breaks it: `¬` / `∃` / `False` / `≠`); (3) an independent theorem showing "no problem" after adding the condition or fix. The three theorems must be registered in the file with
  `-- @proof-triple positive: ...` / `negative: ...` / `hardened: ...`; missing any one is red under
  `scripts/lean_proof_triple.py` and cannot be merged. See `lean/README.md` §6.26.

## Commit Messages

Use Conventional Commits:

```text
feat(core): add strong conjunction ⊗ operation
fix(parser): fix right-associative implication precedence
docs(readme): document the netlist format
test(circuit): add combinational loop detection case
```

## Reporting Issues

Please describe the following in [Issues](https://github.com/bfxh/ternary-logic-analyzer/issues):

- which ternary semantics you use (Kleene / Łukasiewicz / Bochvar);
- the minimal reproducible input (expression or netlist);
- actual output and expected output.