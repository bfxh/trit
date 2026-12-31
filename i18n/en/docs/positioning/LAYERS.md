# Layering and placement specification (operators / algorithms / learning / production chain)

> In one sentence: **this repo is a foundation, not a toolbox**. Operators, algorithms, and learning mechanisms are implemented once here;
> the production chain (the layer that connects the foundation to a specific product/data/service) lives in other repos.
> "Renaming" is not part of this specification — the repo name is `bfxh/trit`; if it is ever changed, that is a separate final step.
>
> The in/out boundary (including data, binaries, cross-repo division) is in [SCOPE.md](SCOPE.md); this file only governs **placement and dependency direction**.
> This file is **criteria**, not wishes. Each rule notes how it is enforced: `表` = registered in `scripts/layers.json`,
> `门` = a script in CI that can fail red, `人` = review only (keep these to a minimum).

## 1. Four-layer definitions

| Layer | Name | Criterion (must satisfy all) | Placement in this repo |
|---|---|---|---|
| **L0** | Semantics and representation (+ foundation pieces) | Only defines value domains/algebra/encoding, or provides common foundation pieces that **do not need to understand upper-layer semantics** (measurement and fixtures); unchanged if any upper layer is replaced | `trit-core` (algebra / ast / parser / value / limits), `trit-bench` (interleaved timing and deterministic generation), `trit-fuzz` (test corpus: random ternary vectors and expressions) |
| **L1** | **Operator library** | Input→output **single-point compute pieces**: given a batch of trits, return a batch of values; clear per-second throughput measure; replaceable element-wise by other kernels | `trit-ops` `trit-dot` `trit-float` `trit-gpu` `trit-attn` `trit-codec` `trit-texture` |
| **L2** | **Algorithm library** | Solves a **problem** (equivalence, satisfiability, counting, quantification, simplification, scheduling, verification); has an oracle to cross-check; correctness before speed | `trit-eval` `trit-sat` `trit-bdd` `trit-mdd` `trit-count` `trit-circuit` `trit-policy` `trit-schedule` `trit-graph` `trit-splat` |
| **L3** | **Learning library** | **Changes parameters**: training loops, quantization/STE, evaluation, manifests and checks; output is weights + reproducible records | `trit-learn` `trit-train` `trit-parts` (including `parts-depth*`) |
| **L4** | Production chain and shells | Connects L0–L3 to a specific product/platform/process: CLI, language server, CI bot, reverse-engineering target, security surface, umbrella crate | `trit-cli` `trit-lsp` `trit-build` `trit-orch` `trit-wasm` `sansheng` `trit-re` `trit-immune` `trit-net` `trit-redteam` `trit-procscan` `trit-gamescan` `trit-unsafe` `trit-capacity` `trit-machines` |

**"There can't be only these four categories" is true** — these four are **placement criteria**, not a directory count. Code that fits none of these layers **does not belong in this repo** (see §4).

## 2. Dependency direction (can fail red)

- Only **upper layers may depend on lower layers**: L4 → L3 → L2 → L1 → L0; same-layer dependencies are allowed but must name the reason (gate: `scripts/layers.py`).
- **Forbidden**: L1 depending on L2/L3 (an operator linking a solver just to run its own benchmark), L2 depending on L3, any cross-layer back edge (gate: `scripts/layers.py`).
- Same-layer dependencies such as `trit-count` → `trit-bdd` must register a reason (one engine serving as a third-party cross-check for another).
- Enforcement: `门` `scripts/layers.py` reads `scripts/layers.json` + internal dependency edges from each `Cargo.toml`, and fails red on back edges.
- Documentation is also placed (who writes where), see [ROADMAP.md](ROADMAP.md) §5: the main library only documents the foundation, project-specific setup stays in the project repo,
  and the main library keeps at most a one-line pointer — do not copy the body.
  Currently **1 cross-layer exception**: `trit-gpu`(ops) → `trit-wspace`(learn), `[dev-dependencies]` only
  (`crates/trit-gpu/Cargo.toml`): GPU tests and examples read WSP artifacts as a CPU reference cross-check.
  **dev-dependencies count as back edges just like dependencies** — `cargo package` strips path dev-deps,
  so the publish closure is unaffected, but "a lower layer reading an upper layer for tests" is still a reverse dependency, so each case must be registered in `allows`
  with its reason; no blanket allowance.
  There was also `trit-graph → trit-learn` (mpnn needed `Ste`),
  eliminated by "sinking `Ste` along with ternary quantization into `trit-core::quant`"; `trit_learn::quant` keeps a same-name re-export,
  so existing import paths and external git pins are unaffected (gate: `scripts/layers.py`).

## 3. Where to put new things (the most painful daily step)

Ask in order; the first "yes" is its layer:

1. Does it merely **change the value domain/encoding** (ternary→quaternary, dual-rail→bit-plane)? → **L0**.
2. Is its correctness claim "**faster/leaner for the same input**", with bit-identical cross-checking? → **L1**.
3. Is its correctness claim "**is this conclusion correct**" (equivalence/satisfiability/counting/quantification/verification), needing an oracle? → **L2**.
4. Does it **change parameters**, producing weights or metrics, needing manifests+checks? → **L3**.
5. Does it answer "**how to use this on some product/platform**"? → that is the production chain, **does not belong in this repo** (put it in the corresponding project repo, depending here via git pin).

**Porting external algorithms** (rewriting an existing algorithm in ternary/quaternary) follows the same path: the port goes into the layer where its **semantics** belong,
and the crate's module header states `移植自 <项目/论文 @ 版本>` and the **differences** (value domain, semantics, precision).
Do not leave it in a project repo just because "it is an algorithm from some project" — that is the root cause of code being moved back and forth.

## 4. Deduplication and screening (you said "screening is too bad / algorithms are completely identical")

Three hard rules, all enforceable as red:

- **One authoritative implementation per capability**. In the registry, each capability has only **one** `authoritative`; a second implementation goes into
  `mirrors` and must carry `measured_gap` (**including numbers**, measured interleaved on the same machine with the same input), `why_kept` (reason to coexist),
  `bench` (reproduction command). Missing any item, or readings without numbers (like "much slower"), or two registered entries for the same capability ⇒ red.
  Enforcement: `门` `scripts/layers.py`'s `check_capabilities` (1 real registration + 5 counterexamples + 10 mutations all caught).
- **The oracle and the tested implementation cannot be the same thing**. Every new L2/L3 implementation names what it cross-checks against (exhaustion / closed form / another engine / upstream reference implementation);
  comparing only against itself does not count as screened.
- **State the scale measure**. Performance claims carry a scale tier (n=?, K=?, bandwidth or instruction count),
  and cross-build comparisons are interleaved (thermal drift of ±25% can turn 32% into 13%).

## 5. How external projects consume this (decided: git pin + tag)

- Production-chain repos write `trit-ops = { git = "https://github.com/bfxh/trit", tag = "v0.12.x" }`,
  **without copying source or vendoring**.
- The foundation side promises: **the public API of L0/L1/L2 changes only at tag boundaries**; to change a signature, first ship `deprecated` for one tag,
  and only remove it at the next tag. Production-chain adapter code can therefore keep a single thin pin layer instead of copying glue into every project.
- Publish-surface rules unchanged: publishable crates must not depend on `publish = false` crates (gate: `scripts/publish_graph.py`).

## 6. Renaming is a separate action

The repo name stays `bfxh/trit`. If it really is renamed, the order is fixed:
① the gates of this specification enter CI first and are green; ② all external git pins become tag dependencies and can build independently;
③ change remote + doc references + `_handoff` trio in one go; ④ keep a redirect for the old name and measure whether cargo follows redirects —
**if measurement fails, do not rename**, and record the evidence in CHANGES.

## 7. Current gaps (no whitewashing)

- **The first case is measured** (A357): there are two CPU bit-parallel dot products — `trit-dot` (u64, popcnt dispatch) and
  `trit-gpu`'s CPU mirror (u32, verbatim WGSL mirror). Interleaved 9-round measurement: **u64 7.6–12.5 ps/trit,
  u32 48.1–50.7 ps/trit, 3.9–5.7× slower across three scale tiers, no crossover** (`benchmarks/dot_variants/src/main.rs`).
  ⇒ The disposition is not deleting code but **defining its nature**: use `trit-dot` for CPU throughput; `trit-gpu`'s bit width is locked by the GPU side,
  so it serves only as the bitwise cross-check baseline for the GPU kernel. The rationale is written in the header comment of `crates/trit-gpu/src/lib.rs`.
- The "toolbox" wording in README/`DESIGN.md`/`sansheng` has been changed to "foundation"; leftover "toolchain" in other repo docs
  means **compiler toolchain** and is not wrong; leave it.
- The gate itself has not entered CI yet: the entire `.github` directory is claimed by another session (awaiting narrowing), so for now we rely on
  `python scripts/layers.py` locally failing red + 5 mutations pinning the criteria.