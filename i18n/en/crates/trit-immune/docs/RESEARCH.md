# Research Notes: Meshing Points Between External Tech and This System

> 2026-10-31 research round: six directions, each answering the same question — **does this tech's semantics mesh with the ternary immune
> system?** Mesh → implement; no mesh → only record (prevent academia for academia's sake).
> Status: ✅ implemented / 🔜 queued (with trigger condition) / 📝 recorded (explicitly not doing and why).

## I. Belnap Four-Valued Logic → Contradiction Detector ✅

**Source**: Belnap 1977 "How a computer should think"; Arieli & Avron, *The value of
the four values*, Artificial Intelligence 1998 (cited 385+). FOUR =
{T, F, U (no information), ⊥ (both/contradiction)} — designed for multi-source information bases, "both" explicitly represents contradiction.

**Mesh point**: K3 AND folding compresses contradiction into bad-news dominance (red team `-1` + CI `+1` → `-1`),
but **contradiction itself is information** — the same node judged opposite conclusions by two sources is exactly a
signal that "someone is wrong", worth human look. The ledger (VerdictEvent history) already stores contradiction evidence, just no view consumes it.

**Implementation**: `dag::contradictions()` — nodes that historically had both `-1` and `+1` and are not isolated,
output a 0-state candidate queue. Does not change the Trit kernel (K3 semantics unchanged), it is an **incremental view** above the ledger —
Belnap's ⊥ does not enter storage, only derived from the ledger at query time. Isolated nodes are not reported repeatedly (already looked at).

## II. Attack Graph (Sheyner Line) → Breach Source Traceback ✅

**Source**: Sheyner et al. "Tools for Generating and Analyzing Attack Graphs"
(model checking to generate attack graphs, cited 365+); Palma et al., Computers & Security 2025 survey.
Attack graph = graph model of attacker-reachable paths, standard form for multi-step attack-chain analysis.

**Mesh point**: the system already has "branch = attack vector" + (min,max) propagation (**will it be breached**),
what's missing is "**where it was breached from**" — penetration-path attribution. Sources folded by merge_gate (causal-chain ancestors /
anchored attack branches / cross-tree edges) are themselves three forms of attack paths.

**Implementation**: `dag::breach_sources(target) -> Vec<(NodeId, BreachKind)>` — list all
sources pulling target toward `-1`, `BreachKind` marks path kind (Ancestor/AnchoredAttack/
CrossLink). **Strictly aligned** with the same sources folded by merge_gate — "why the gate went bad" and
"red-team penetration path report" are two readings of the same ledger, never contradicting.

**🔜 Follow-up (trigger: cross-repo penetration report demand appears)**: complete path enumeration for multi-hop CrossLink
(graph search + depth limit against explosion), producing end-to-end attack chains.

## III. in-toto / SLSA / VEX → Verdict Interop Export ✅ (VEX Part)

**Source**: [in-toto](https://in-toto.io) (signed attestations bind metadata to artifacts),
[SLSA](https://slsa.dev) (supply-chain maturity levels, provenance expressed in in-toto format),
[OpenVEX](https://openssf.org/projects/openvex) (minimal interoperable VEX implementation),
CISA "VEX Minimum Requirements". VEX four states: `affected` / `not_affected` / `fixed` /
`under_investigation`.

**Mesh point**: the question VEX answers is **isomorphic** to ternary verdict — "is this component affected by this vulnerability".
And `fixed` must have evidence (was affected, now fixed), exactly aligned with ledger discipline.

**Implementation**: `vex.rs` — `export_vex(dag, author, product)` outputs OpenVEX v0.2.0
JSON. State mapping: `-1→affected`, `0→under_investigation`, `+1→not_affected`,
+1 with history containing -1→fixed (**ledger-derived**: without once -1 evidence must not declare fixed —
same discipline as "author ticks ≠ +1", VEX doc must not be more optimistic than ledger).

**🔜 Queued (trigger: need to attest to SBOM ecosystem)**: HMAC-signed attestation
(reuse `auth.rs`), aligned with in-toto statement form (subject=artifact, predicate=verdict set).

## IV. Kani Model Checking → GOAL.md Upgrade ① Full Form 🔜

**Source**: [Kani](https://github.com/model-checking/kani) (AWS, Rust model checker,
symbolic execution + CBMC). Proof harness exhaustively enumerates **all** input space with symbolic values, an order of magnitude
stronger than random property tests (random = sampling, Kani = bounded exhaustive).

**Mesh point**: the five property-test invariants (`tests/properties.rs`) are ready-made harness material:
K3 AND monotonicity, merge commutativity, gate monotonicity — all propositions "should hold for any input".

**🔜 Implementation (not in regular tests, zero-dependency unaffected)**: `verify/` directory holds
`#[cfg(kani)]` harness, README explains `cargo kani` usage. Trigger: install Kani locally
(`cargo install --locked kani-verifier`). Kernel code unchanged.

## V. Differential Dataflow / DBSP → Incremental Propagation 📝 Recorded

**Source**: McSherry et al., "Differential Dataflow" CIDR 2013 (iterative generalization of IVM,
cited 337+); Murray et al. Naiad/timely dataflow; Budiu et al. DBSP.

**Why recorded not implemented**: current contamination propagation is full Bellman-Ford (thousand-node stress test passes).
Incrementally maintaining the (min,max) semiring is not monotone in the "getting better" direction (`-1→+1` must retract already-spread contamination),
needs differential-level tech — complexity magnitude far beyond current need. **Trigger: reopen this case at 10k nodes ×
high-frequency changes.** (Against over-engineering: doing it now trades complexity for unneeded performance.)

## VI. Datalog / Well-Founded Semantics → Logical Semantics Positioning 📝 Recorded

**Source**: Van Gelder et al. 1991 WFS (Datalog semantics with negation, naturally ternary:
true/false/undefined — corresponds to K3's +1/-1/0); McSherry 2018
"Incremental Datalog with Differential Dataflows".

**Reason for recording**: gate decision = least fixed point with negation on causal chain, WFS's undefined is exactly
the semantic grounding of 0-state residency — this gives GOAL.md's theory chapter a positioning "we did not invent ternary,
we stand on WFS's shoulders". No code needed, cite when writing the paper.

## VII. Upstream trit-codec Compressed States → Cost-Effectiveness Assessment (Added 2026-10-31)

**Source**: `crates/trit-codec` of the bfxh/trit workspace (publish=false experimental layer):
`pack` (5 trit/byte = 1.6 bit/trit binary packing), `plan` (choose encoding by distribution),
`rle`/`delta`/`sparse`/`hamming`/`checksum` (GF(3) error correction/checksum).

**Assessment conclusion: compressing journal text = cost-effectiveness fails**. All trit-codec encoders act on
**ternary sequences** (`&[Ternary]`); journal is text lines (the bulk is title/note strings
and HLC timestamps), ternary encoders cannot help text — the right solution to journal size is
the existing snapshot cache (replay cost) + backup archiving (size bound), not compression.

**Adopted part ("if it doesn't work, write our own")**: storage compression of ternary data is a real need
(batch verdict serialization), self-written zero-dependency `TriPack` (`bitparallel::tri_pack/tri_unpack`,
5 trit/byte, slot order base-3⁵, all 13 invalid byte values explicitly error) —
20% smaller than dual-rail TriWord (2 bit/trit, 32-trit block alignment) with no block-tail waste;
isomorphic to upstream pack (cross-checkable in PR branch, standalone repo stays zero-dependency).

**🔜 Trigger**: when batch verdict export of TriWord/TriWord (binary carrier for VEX/attestation)
demand appears, TriPack is plug-and-play.

## Research Method Memo

Three criteria for judging mesh (actually used this round):
1. **Semantic alignment**: does the external concept correspond one-to-one with some existing primitive of this system (e.g. VEX four states
   ↔ Trit+history)? Correspond → interoperate; not → force-fit;
2. **Ledger discipline not broken**: no export/view may be more optimistic than the ledger (fixed must have -1 history);
3. **Mechanically executable**: deliverables must be pure functions + deterministic tests, leaving no "by human eye" gap.