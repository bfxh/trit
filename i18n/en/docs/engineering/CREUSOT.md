# Creusot Evaluation: Not Mandatory This Round

> Positioning: M4.4 evaluation report answering whether Creusot enters `scripts/verify.py` / CI.
> Conclusion: **do not integrate (this round)**. No new engine, no CI job, no `creusot-std` dependency.
> Boundary: evaluates integration cost and benefit only, not Creusot's proving power; local testing stopped at installation, never reached the first proof, and the failure below is recorded as evidence too.

## 1. Conclusion and Reasons

1. **Highest platform and installation cost.** Upstream CI covers only `ubuntu-latest` (x86_64-linux) and `macos-latest` (aarch64-darwin), no Windows; the install chain is cargo + opam + Why3 + why3find + alt-ergo / z3 / cvc4 / cvc5, and a cold start must create a local opam switch. On a 2 vCPU / 4 GB Ubuntu 22.04 machine, about 35 minutes still left it stuck at opam initialization, not reaching proving.
2. **Overlaps with the existing three proof layers.** The same `Ternary` operators already have three pieces of evidence: Verus's 188 verifications (`verus/` standalone workspace), Kani's three harnesses (inputs `u8 % 3`, covering 3×3 combinations), and proptest's 18 laws (256 cases per module). Creusot would prove the same set of propositions again, adding no coverage.
3. **Highest annotation and maintenance cost.** Creusot contracts are Pearlite, written in source or maintaining a parallel spec crate; the toolchain pins nightly (currently `nightly-2026-12-06`, also needing `rustc-dev`, `llvm-tools`), and Why3 and solver versions must be pinned together. For the pace of "one item, one PR; nine gates + 10-minute CI feedback", this is a long-term burden, not a one-time integration.

## 2. Upstream Facts (2026-12-13, master)

| Item | Reading |
|---|---|
| Version | `0.17.0-dev` (`cargo run --bin creusot-install -- --help` output) |
| Rust toolchain | `nightly-2026-12-06`, components `rustfmt` / `rustc-dev` / `llvm-tools` |
| Upstream CI platforms | `ubuntu-latest` (x86_64-linux), `macos-latest` (aarch64-darwin); no Windows |
| Install entry | `./INSTALL` (cargo + opam + curl), creates local switch at `$XDG_DATA_HOME/creusot` |
| Provers | Why3, why3find, alt-ergo, z3, cvc4, cvc5; `--external` can reuse system ones |
| Usage entry | `cargo creusot`, translates Rust to Coma then hands to Why3 |
| Specification language | Pearlite, depends on `creusot-std` |

Upstream docs explicitly recommend `./INSTALL` or nix; the nix flake `systems` also only has `aarch64-darwin` and `x86_64-linux`. Windows dev machines are outside coverage, inconsistent with this repo's daily Windows local + Linux CI setup.

## 3. Local Measurement: Stopped at Installation

Environment: Ubuntu 22.04 (kernel 6.6), 2 vCPU, 4 GB memory, about 9.7 GB free disk.

| Step | Command | Result |
|---|---|---|
| 1 | `apt-get install opam ocaml-nox z3` | Success: opam 2.1.2, OCaml 4.13.1, z3 4.8.12 |
| 2 | `git clone --depth 1 creusot` | Success (9603 files) |
| 3 | `cargo run --bin creusot-install -- --help` | Success, dev build 47 s |
| 4 | `./INSTALL --external z3` | Failure: `Opam has not been initialised`, exit 1 |
| 5 | `opam init --bare -n -y --disable-sandboxing default https://opam.ocaml.org` | Index fetched, but timed out at 180 s (rc=124) |
| 6 | `opam switch create … ocaml-system` | Failure: `No compiler matching 'ocaml-system' found` |

Step 4's failure is not an argument problem: `INSTALL` assumes opam is already initialized. Step 5 printed `[default] Initialised` before timeout, but the process did not exit; step 6 shows this opam root has no registered system compiler and still needs the "download OCaml source and compile" path. The evaluation budget ended here, **producing no Creusot proof readings**.

This is not "Creusot cannot prove", but "the fixed cost of integrating it already exceeds this round's acceptable range". Recording this failure is more useful than copying "needs nightly + Why3": it shows cold start on a clean runner is not cheap, and CI cache failures will look bad.

## 4. Relationship to the Existing Three Layers

| Layer | Location | Coverage | This-round conclusion |
|---|---|---|---|
| Verus | `verus/` standalone workspace | `Ternary` / B4 scalar and algebraic laws, 188 verified | Integrated, continues as main proof |
| Kani | `crates/trit-core/kani/proofs.rs` | `not_involution` / `and_commutes` / `de_morgan`, 3×3 combinations | Integrated, runs every CI round |
| proptest | `crates/trit-core/tests/proptest_algebra.rs` | 6 laws per algebra × three algebras, 18 tests | Integrated, runs every CI round |
| Creusot | None | Would cover the same operators | **Do not integrate** |

Creusot's differentiated ability is ownership, aliasing, `unsafe` boundaries, and panic/overflow freedom; those properties are not currently proof targets of `trit-core`, and the bit-plane/concurrency paths actually needed are not Creusot's strength either (the former is integer bit operations, the latter wants model checking like loom). In other words: **integrating it now proves answers we already have; the new questions to prove are not a good fit.**

## 5. If Re-evaluated Later: Minimal Form

Re-evaluate only if any of these holds:

- an **aliasing or ownership** property appears that neither Verus nor Kani can express, and it is truly on a critical path;
- upstream provides a prebuilt Linux package without opam, or an official CI image / nix shell that cuts cold start under 10 minutes;
- we are willing to maintain an independent `creusot/` workspace (isomorphic to `verus/`), rather than writing Pearlite contracts into production crates.

Even then, integrate only in a **non-mandatory** form:

- independent workspace, `publish = false`, not a runtime dependency;
- only one set of smoke specs (negation involution, AND commutativity, De Morgan) to prove toolchain reproducibility first;
- scheduled / nightly job, 15-minute timeout, failure does not block PR; cache `~/.local/share/creusot` and opam switch;
- pin the three versions together: Creusot commit, nightly, solver versions; do not chase latest.

## 6. Re-evaluation Record

| Date | Conclusion | Basis |
|---|---|---|
| 2026-12-13 | Do not integrate mandatory | Local installation over budget (§3); overlaps Verus / Kani / proptest coverage (§4); no Windows support (§2) |