# ADV Bridge: Positioning, Takeover Mapping, and Data Contamination Pipeline

> Subject: bfxh/ADV (unified-rx) — local tool platform: MCP + team web pages, 89 tools / 15 domains,
> pure stdlib discipline, "AI keeps only the decision layer; deterministic grunt work sinks into local tools".

## I. Positioning (Clear First)

- **trit-immune = ternary adjudication kernel (order layer)**: `{-1,0,+1}` algebra, causal DAG, gates, propagation,
  HLC time, multi-replica sync. It does no scanning, no IDE, no LSP.
- **ADV = tool platform (execution layer)**: scanners, IDE tools, hub pipelines, gate scripts. It does not adjudicate,
  does not keep ledgers, does not sync.
- The relationship is not "replacement" but **pulling adjudication authority upward**: ADV's tool surface keeps working,
  but all **findings** go uniformly to the kernel for calibration, accounting, propagation, and merging — ADV's verdict is binary text (definite/clue),
  with no algebra, no causal time, no multi-replica sync; these three are exactly why the kernel exists.

## II. Takeover Mapping (ADV → trit-immune)

| ADV status | Kernel takeover | Note |
|---|---|---|
| `bug_scan`'s definite / clue two levels | `scan::Rule(Dispositive / Heuristic)` | definite → `-1` (the rule is the vulnerability itself), clue → `0` (frozen into the red-team queue) — directly aligned with ADV H3's measured precision≈1.0 scanner |
| `secrets_hunt` credential leak scan | Dispositive rule | A credential leak is the vulnerability itself; no exploit needed to falsify |
| `rust_taint_scan` / data-flow gate | `CrossLink` taint edge + `propagate` | taint's definite/naive grading → edge passes value `-1/0`; the `(min,max)` semiring gives a recomputable impact surface, replacing textual taint ledgers |
| `[untrusted-content]` prefix (B3 stance) | `Message` node + `quarantine` | Untrusted marking upgrades from "text prefix" to "causal-chain isolation + 0-state propagation along the chain" |
| `hallucination_guard` (A-arm agreement rate 1.0) | Keep criterion, events enter DAG | Guard disagreement events land as Message nodes and become auditable causal facts |
| `lesson` lesson memory (H4: 0/8→3/8) | lesson = Message node | Lessons are referenceable, isolatable, syncable across replicas — ADV's memory is keyword search, no causality, no isolation propagation |
| hub ledger (hash chain, honestly marked `unsigned`) | journal + HMAC-SHA256 frames | The kernel verifies both "not modified" and "origin" (PSK); ADV's honest attitude toward "cannot verify who signed" is worth keeping and advancing |
| `breaker` tool circuit breaker | Absorb (server rate limiting to do) | Same tool + parameter window over threshold trips — worth copying at the server layer |
| Performance gate statistical decision (5 rounds + Bootstrap 95% CI three-state) | Absorb (use when building performance gates for merge) | The measured conclusion "single-point ratios inevitably false-red" is directly reusable |

## III. Where ADV Is Stronger Than the Kernel and Needs Absorbing

Tool surface scale and evaluation discipline (two-arm A/B, hallucination guard criteria, local gate 37 steps, PR discipline), LSP integration,
cross-tool vocabulary. These **stay in ADV** and feed the kernel through the bridge protocol; the kernel does not reinvent tools.

## IV. Data Contamination Pipeline (Mandatory; "Refining One's Own Project" and the Future Website Follow the Same Discipline)

1. **All external content lands as `Message` nodes + automatic `quarantine`** (0-state propagates along the chain), never directly ±1 —
   web pages, crawl logs, others' output, user input, same rule;
2. Scan findings go through the `scan` calibration protocol — **scanners never produce `+1`** (innocence is not safety);
3. Every byte entering the causal chain is in the journal (append-only + optional frame HMAC) — **no off-ledger data**;
   any intermediate conclusion produced during extraction (refining) must enter the ledger as a Delta to take effect;
4. Across replicas accept only signed frames (PSK-HMAC); replaying old frames is harmless (stamp dedupe + total-order LWW);
5. Context export for AI: `render`/logs attach node kind and isolation mark, **isolated subtrees are excluded by default**,
   pending manual release — preventing contaminated history from back-contaminating new sessions, new corpora, new training data;
6. Future website is isomorphic: user/crawl input = Message nodes; render output = read-only surface (render/gate/suspects);
   all write surfaces go through gates; all outbound traffic goes through `net::check_url` (http/https only, reject localhost/loopback/
   private networks/reserved addresses, re-check each IP after resolution).

## V. High Concurrency: What If AI Merges at High Frequency

- **Single journal single writer** (append-only) — high-frequency AI should not fight over one lock; instead each opens a replica (own writer id),
  merging via `/v1/deltas` or anti-entropy; writer count scales horizontally, not by a bigger lock;
- **Merge commutativity is pinned by tests** (independent of input order, idempotent, verdicts land exactly without cross-talk) — high-frequency merges
  need no global lock order; conflict = LWW later writer wins and both histories are kept;
- Server reads more than writes: `RwLock`, parallel reads / serial writes; 6 writers × 50 Deltas multi-order shuffle convergence stress test in
  `tests/sync.rs::high_frequency_merge_six_replicas_is_order_independent`;
- Concurrent read/write verified in `tests/server.rs::server_handles_concurrent_readers_and_writers`.

## VI. Related Work (Papers and Systems)

- CRDT: Shapiro, Preguiça, Baquéro, Zawirski, *Conflict-free Replicated Data Types* (SSS 2011)
  — the kernel ≈ state merge + per-node LWW register + append log;
- HLC: Kulkarni, Demirbas, Madeppa, Avva, Leone, *Logical Physical Clocks* (SNAML 2014);
- delta-state CRDT and anti-entropy (pull/push/push-pull) — academic origin of `anti_entropy`;
- Kleppmann, *Designing Data-Intensive Applications* (Ch. 5 replication, Ch. 9 consistency and consensus);
- git object model — content addressing is isomorphic to this journal's stamp addressing; "log is database" is isomorphic to Event Sourcing.
