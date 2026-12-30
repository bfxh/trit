# Reference implementations in other languages

This directory holds `trit`'s cross-language **reference implementations** and **interop contract drafts**, so other languages can directly read ternary semantics, balanced ternary, 5 trits/byte and the admission table, and different implementations can cross-verify each other — not to port the whole Rust workspace.

For the machine-readable coverage ledger, per-item `skipped` and steps to add a language see [CONTRACT.md](CONTRACT.md).

## Hard rules

1. **Not default**: not in the Cargo workspace, not depended on by any Rust crate, not part of default release or versioning; conformance and port contract gates run separately.
2. **Not a stable API**: reference implementation APIs have no compatibility promise and may be rewritten or deleted at any time.
3. **Unified interop**: stable semantics and byte formats must follow the [interop contract](../interop/spec/v0.md); frontier ideas may only enter experimental profiles and must not pollute the stable core.
4. **Zero external dependencies**: reference implementations depend only on the standard library; no models, training frameworks or binary off-the-shelf pieces.
5. **Conclusions still use A/B/C/D**: performance/accuracy conclusions must carry a binary baseline and be classified per [`docs/positioning/TERNARY-BOUNDARIES.md`](../docs/positioning/TERNARY-BOUNDARIES.md).
6. **Stay minimal**: each implementation covers only the minimal slice "able to read the semantics"; full capability follows the Rust workspace.

## Language priorities (finalized 2026-11-08)

| Tier | Language | Role | Does | Does not |
|---|---|---|---|---|
| **Tier 0** | **Rust** | Main kernel / reference implementation | Ternary logic, SAT/BDD, codec, CLI/WASM; the only default implementation | Not rewritten in Java/Go |
| **Tier 0** | **Assembly** | Ternary/multi-valued hot spots and verification | Bit-sliced K3/Ł3/B3, 5 trits/byte, popcount/dot product, GF(3), Belnap 4-valued bit planes | Does not replace Rust's maintainable reference implementation; no "faster" claims without baseline |
| **Tier 1** | **C** | Portable ABI / embedded / WASM | header-only K3 + 5 trits/byte + gate table; FFI baseline | No SAT/BDD |
| **Tier 1** | **C++** | Ecosystem integration | Games, EDA, HFT, Unreal adaptations | Does not duplicate C's work |
| **Tier 1** | **Lean 4** | Formal semantics | K3/Ł3/B3 laws, admission table, codec invariants; hooks into the `openai/math` Lean ecosystem | No runtime |
| **Tier 2** | **Java** | JVM integration layer | Minecraft, Android/multi-device, enterprise adaptation | Does not rewrite the kernel; does not compete with Rust on performance |
| **Tier 3** | **Go** | Agents / infrastructure | DeepSeek-Reasonix, Docker/CLI/control plane | Does not expand the ternary kernel; keeps only a minimal reference |

> Assembly and Rust are both Tier 0 but with different duties: Rust is the maintainable, auditable reference implementation; Assembly is **performance and feasibility verification of hot/multi-valued paths**. Any "assembly is faster" conclusion must compare against C/Rust with the same algorithm, same data, same baseline.

Lean 4 formalization entry: [`interop/lean/`](../interop/lean/) (K3/KGate/Belnap4/pack5 core theorems; Lean 4.37.1, no Mathlib). `openai/math` external evaluation see [`interop/lean/openai_math/`](../interop/lean/openai_math/).

## Java selection

> The following assumes **MC = Minecraft Java Edition**; if MC means Mission Critical, the selection changes.

**Main plan: Java 17 bytecode baseline + Java 21 LTS toolchain, pure Java core + two thin adapters.**

- Core: K3 + 5 trits/byte + `KGate`, zero native dependencies; heavy work like SAT/BDD/ATPG calls Rust via JNI/FFM/sidecar. On Java 21 FFM is still preview; for stability use JNI or sidecar; FFM only recommended on Java 22+.
- Why not Java 8/11: new MC and the enterprise side are already on 17/21; 8/11 are maintenance-only, no new work.
- Why not Java 25 right away: Android and multi-version MC compatibility matter more; Java 21 is the steadier intersection, 25 can be an optional enterprise build.
- Adapter priority:
  1. **Minecraft (Fabric + NeoForge)**: this is the surface Rust ternary can least replace — mods must run on the JVM, distributed via Modrinth/CurseForge. Core does not depend on Minecraft classes; adapter only does entry mapping, reducing version churn.
  2. **Android / multi-device**: Java 17 + Gradle; UI can use Kotlin, core stays Java; desktop JavaFX/CLI, games can use libGDX.
  3. **Enterprise backend**: Spring Boot 3 / Quarkus starter, only when there are customers; do not stuff Spring into the core.
- **"Enterprise-grade" is an engineering standard, not a framework**: JUnit 5 + jqwik, JMH, Jazzer, Revapi/japicmp, OWASP dependency-check, CycloneDX SBOM, JPMS, Javadoc, Java 17/21/25 × OS CI, SemVer, signed releases.
- If only one adapter can be chosen: **MC first**. Multi-device can reuse the same core; enterprise backend is least ternary-specific, and a Rust sidecar can serve it too.

**Rust can replace ternary math, but not the JVM host surface** — MC mods, Android runtime, enterprise middleware: that is the part Java is worth doing.

## Assembly route (Tier 0, priority second only to Rust)

Assembly **must do ternary/multi-valued**. "Assembly" here does not mean rewriting the whole library in assembly, but:

1. **Hot kernels**: bit-sliced K3/Ł3/B3, 5 trits/byte pack/unpack, popcount/dot product, GF(3), Belnap 4-valued bit planes.
2. **Target ISAs**: x86-64 (AVX2/AVX-512/BMI2), ARM64 (NEON/SVE); RISC-V as follow-up.
3. **Verification discipline**:
   - scalar reference + exhaustive truth tables + random vectors + cross-word boundaries + all `+1`/`-1`/alternating/single-point;
   - same algorithm, same data as C/Rust intrinsics comparing cycles/byte;
   - every assembly rule must have differential/mutation tests; compile errors, crashes, zero assertions do not count as detection;
   - must not bypass bounds checks or introduce undefined behavior; side-channel review required.
4. **Interop**: assembly implementations must pass unified golden vectors; must not invent semantics.
5. **Conclusion caliber**: assembly on a binary ISA is a **Class B (binary simulation of ternary) optimization**, not a Class A native dividend; SAT/BDD/ATPG are Class D algorithmic bottlenecks, not an assembly priority target.

## Ternary interop contract

Stable core, experimental profiles and golden vectors are split into [`interop/`](../interop/README.md):

- Spec: [`interop/spec/v0.md`](../interop/spec/v0.md)
- Vectors: [`interop/vectors/`](../interop/vectors/)
- Schema: [`interop/schema/vector.schema.json`](../interop/schema/vector.schema.json)

Implementations must pass all vectors of the declared profile; hand-written exhaustive vectors are the spec, random long vectors are regression only. Do not generate expected values from the implementation under test to prove itself.

## Current implementations

Each implementation directory holds a `port.json` registering `complete` / `partial` (must list each `skipped` item) / `out_of_scope` per golden vector file. The table below, `port.json` and `interop/vectors/` are reconciled and generated by `scripts/other_languages_gate.py`:

<!-- PORT-TABLE:START -->
| Language | Path | Role | belnap4 | belnap4_bitplane | bulk | k3 | k3_bitplane | kgate | pack5 | CI job |
|---|---|---|---|---|---|---|---|---|---|---|
| Lean 4 | `interop/lean/` | Formal semantics anchor (no Mathlib) | 36/36 | 8/8 | 30/30 | 21/21 | 7/7 | 9/9 | 657/657 | `lean` |
| asm | `other-languages/asm/` | Ternary hot kernel verification (scalar/intrinsics/asm) | 36/36 | — | — | 21/21 | — | — | **642/657** | `asm` |
| asm-arm64 | `other-languages/asm-arm64/` | GF(3) NEON kernel benchmark | — | — | — | — | — | — | — | `arm64-neon` |
| C | `other-languages/c/` | core reference slice (header-only) | — | — | — | 21/21 | 7/7 | 9/9 | 657/657 | `c` |
| Go | `other-languages/go/` | K3/KGate/pack5 reference implementation | — | — | — | 21/21 | — | 9/9 | 657/657 | `go` |

Partial coverage:
- **asm** `pack5`: 642/657, missing 15 (error vectors covered by scalar/main repo, asm fast path skips them; per-item ids in `other-languages/asm/port.json`).

`—` = `out_of_scope` (profile not promised); `**x/y**` = partial; y/x equal means complete.
<!-- PORT-TABLE:END -->

## Evaluation of other languages

| Language | Role | Reason | Boundary |
|---|---|---|---|
| **C++** | Tier 1 | Games/EDA/HFT/Unreal have FFI needs; long-lived language | header-only; does not duplicate C |
| **Zig** | Optional | Modern C alternative; explicit allocators, comptime, C ABI friendly | Same scope as C; do it when there are consumers |
| **C#** | Optional | .NET ecosystem, `Span<T>`/SIMD, enterprise integration | Do when there are .NET consumers |
| **Python** | Teaching/alignment | Teaching, prototyping, NumPy bit-parallel demos; pure Python unsuited for performance paths | Per this repo's `AGENTS.md`, only an alignment baseline, no production implementation |
| **TypeScript/JS** | Demo/glue | Browser demos and WASM bindings; `BigInt` slow | No hand-written high-performance kernels |
| **Swift** | Optional | Apple ecosystem, value types and SIMD friendly | Do when there are iOS/macOS consumers |
| **Julia** | Research | Numerics/multiple dispatch suit ternary floating point and array experiments | Research prototype only, not a production kernel |
| **Haskell/OCaml/F#** | Semantics/teaching | ADTs express ternary semantics naturally | Only semantics and truth tables, no performance |
| **PHP/Ruby/Perl/Lua/R** | Not recommended | Unless clear host embedding needs, maintenance cost exceeds benefit | Prefer reuse via C/WASM |

## Minimum requirements for a new language

- A readable `README.md`: scope, non-goals, mapping to Rust/Lean semantics, how to run.
- A `port.json` (format in [CONTRACT.md](CONTRACT.md)): each golden vector file explicitly registered
  `complete` / `partial` (per-item `skipped`) / `out_of_scope`, bound to a CI job.
- A minimal test set: K3 truth tables, balanced ternary round-trip, 5 trits/byte, boundaries and overflow.
- Must pass interop golden vectors; must not invent semantics or byte order.
- No external dependencies; do not copy Rust's internal implementation details.
- Write conclusions under the A/B/C/D framework of [`docs/positioning/TERNARY-BOUNDARIES.md`](../docs/positioning/TERNARY-BOUNDARIES.md); no binary baseline means no performance conclusion.

## One-line ranking

**Rust kernel + Assembly hot/multi-valued verification; C/C++/Lean 4 long term; Java for the JVM host; Go for agents/infrastructure.**