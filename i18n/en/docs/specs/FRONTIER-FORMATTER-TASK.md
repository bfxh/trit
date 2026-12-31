# Task: Frontier Formatter (prettier-like) — Rust Rewrite, Comprehensively Stronger

## Level and Equivalence

**S** (cross-implementation, new abstraction, independent oracle, negative results allowed); estimated 3–10 days; can run as 1 parallel line alongside others.

## Starting Point

- Repository: `bfxh/trit`
- Branch: `feat/frontier-formatter`
- Start SHA: use the prevailing `origin/main` SHA at dispatch time
- Environment: Rust 1.89+; Node 20+ (**oracle only**, not part of deliverables)

## Required Reading (In Order)

- `docs/specs/FRONTIER.md` §1.4 (outperformance without quality regression: baseline / readings / negative results)
- `docs/AGENT-TASK-STANDARD.md` §2 (four S-level thresholds)
- `docs/tech-stack-policy.md` (new `.py` only in test paths; implementation in Rust)
- `docs/positioning/LAYERS.md` (criteria for where new code goes)

## Goals (G1..G5)

| ID | Goal | Criterion (reproducible) |
|---|---|---|
| G1 | Semantics preservation | After formatting corpus C (≥200 JS/TS/JSON/Markdown files), **token sequence unchanged**: parse both sides with the oracle and compare token streams, DIFF 0 |
| G2 | Idempotence | `format(format(x)) == format(x)`, 0 counterexamples on the corpus |
| G3 | Throughput and concurrency | Same machine, same corpus: single-thread throughput ≥ **2×** prettier; 4 threads ≥ **3×**; peak RSS ≤ prettier |
| G4 | Comments and blank lines | Comments not lost, not reassigned; consecutive blank-line folding rules match prettier (asserted per case) |
| G5 | Integration into default chain | Register in `docs/specs/DEFAULT-TOOLS.json`; replace one real call site and keep a fallback switch |

## Baseline (measured 2026-11-28, prettier 3.10.1)

Oracle: prettier **3.10.1** (Node 20+, `prettier.format` API, single process).

| Metric | Reading |
|---|---|
| Corpus | 250 files / 1,296,600 bytes (10× mixed templates: JS functions / TS interfaces / JSON config / Markdown docs) |
| Best single run | 943 / 949 / 960 ms (3 independent runs, best of 3 rounds each) |
| Throughput | **1.29–1.31 MiB/s** (single-thread) |
| Peak memory | RSS 264–277 MB; heapUsed 114–177 MB |

G3 conversion from this: single-thread ≥ **2.6 MiB/s** (2×), 4 threads ≥ **3.9 MiB/s** (3×), RSS ≤ **265 MB**.
Readings vary by machine; re-measure on the same machine at dispatch and replace this section.

Reproduction points (corpus and scripts go in a temp dir outside the repo, not committed):

1. Corpus: 10 groups of mixed templates (JS function bodies / TS interfaces + generics / JSON nested objects / Markdown multi-level headings), each group copied into 25 files to reach ~1.3 MB;
2. `npm init -y && npm i prettier@3.10.1`;
3. Bench script runs `await prettier.format(text, {parser})` per file, parser by extension (`.js`→`babel`, `.ts`→`typescript`, `.json`→`json`, `.md`→`markdown`), warm up 1 round then time 3 rounds taking best, also printing `process.memoryUsage()` rss/heapUsed;
4. Record machine specs (cores / memory / OS) — readings are not comparable across machines.

Readings and negative results go in this card or `CHANGELOG.md`; **do not write to `docs/results/`** (that directory is a public-tree forbidden zone).

## Non-Goals

- Do not implement prettier's full plugin ecosystem (only JS/TS/JSON/Markdown core).
- Do not change prettier option semantics (`semi` / `singleQuote` / `printWidth`, etc. stay compatible).
- Do not introduce a Node/JS runtime as a production dependency (oracle used only in tests and bench).

## Acceptance (Reproducible)

```bash
# 语义与幂等
cargo test -p <新 crate> --test formatter_corpus

# 性能读数（输出 JSON 行）
cargo bench -p <新 crate> --bench formatter

# oracle 基线（同机、同语料）
node tools/frontier/bench_prettier.js --corpus <语料目录> --out target/prettier-baseline.json
```

Expected: corpus DIFF 0; idempotence 0 counterexamples; throughput and memory all three hit G3 targets simultaneously (if not, record negative result and keep prettier as default).

## Forbidden

- Do not push to `main`; do not raise the `scripts/module_budget_baseline.json` ledger.
- Do not weaken ternary/property criteria; do not write "diff is 0" as "proven equivalent".
- Do not add `.py` on production paths (language policy hard constraint).
- Do not touch `crates/trit-core` ternary semantics (this task only does the formatting layer).

## Failure Modes and Fallbacks

- Syntax not coverable (decorators, JSX edges, deepest nesting of TypeScript type syntax) → record in negative-results table,
fall back to **verbatim passthrough + explicit warning**, never silently rewrite.
- Performance misses G3 target → keep prettier as the default component, state by how much and why; do not "replace first, optimize later".
- Oracle behavior uncertain (prettier version differences) → pin oracle version and record it, do not compare across versions.

## Deliverables

- Rust implementation (new crate, placed per `LAYERS.md` and registered in `scripts/layers.json`).
- Corpus + property tests + bench + oracle script.
- Docs: implementation notes, readings (`docs/results/`), negative results, `DEFAULT-TOOLS.json` registration.
- PR description includes three readings (throughput / memory / concurrency scaling) and oracle version.

## Self-Check List

- [ ] Corpus DIFF 0 and corpus source reproducible
- [ ] Idempotence and comment positions asserted per case
- [ ] All three performance readings present, including items that miss targets
- [ ] `python scripts/module_budget.py` green (new files registered)
- [ ] `cargo test -p trit-policy --test frontier_design` green (default-component manifest complete)

## Implementation Progress (2026-11-28)

Implementation lives in `crates/trit-fmt` (prod layer, zero third-party dependencies); current scope is full JSON + block-level Markdown subset.

| Criterion | Result | Reproduction |
|---|---|---|
| G1 semantics preservation (JSON) | 13 corpus files (including an 84,048-byte large doc) **DIFF 0** against prettier golden; also cross-validated semantic equality with `serde_json` | `cargo test -p trit-fmt --test corpus` |
| G1 semantics preservation (Markdown) | 47 fixture groups **DIFF 0** against prettier 3.10.1; all 199 real `.md` files in the repo can be formatted, **135 (67.8%) byte-identical**, other diff types in negative results | `cargo test -p trit-fmt --test markdown`; real-corpus comparison script is outside repo |
| G2 idempotence | 13 JSON + 47 Markdown, 0 counterexamples | `cargo test -p trit-fmt` |
| G3 throughput (large doc 84,048 bytes) | trit-fmt **12.90 MiB/s** vs prettier 3.10.1 **1.48 MiB/s** (8.7×) | `cargo bench -p trit-fmt --bench format`; prettier side `node bench_single.js big.json 200` |
| G3 throughput (small doc 95 bytes) | trit-fmt **1.76 µs/doc** vs prettier **213.35 µs/doc** | same as above |
| G3 concurrency (4,235,301 bytes / 797 docs) | 4 threads **3.32×**, 8 threads **3.90×** (chunk by bytes; chunk by document count only 2.83×) | `cargo bench -p trit-fmt --bench threads` |
| G4 comments and blank lines | JSON has no comments; Markdown keeps only one blank line between blocks and preserves list looseness (not exactly identical to prettier, see negative results) | — |
| G5 integration into default chain | Integrated: CI `frontier` job runs `--check` on 4 hand-written JSONs, `TRIT_FMT=0` fallback; registered in `docs/specs/DEFAULT-TOOLS.json`; Markdown not yet in CI | — |

### Negative Results (Keep, Do Not Delete)

- Markdown is **block-level** only: embedded languages in fences (json / javascript fences) are not formatted further (prettier does); special indentation of multiline inline code is not reproduced (the "`SHADER_WRITE →` line continuation" in `benchmarks/gpulib-vulkan-compare/README.md` is a counterexample).
- List **lazy continuation** is not absorbed: non-block lines immediately following a block are not merged into the previous item's last paragraph, which appears as one extra blank line in real docs (one instance each in the `AGENTS.md` engineering section and `AGENT-GUARDRAILS.md`).
- Table width approximates by character width: CJK and common emoji align as 2 columns, but grapheme splitting of ZWJ/combined emoji is not done; some combinations remain off by 1 column.
- Separators: first block inside a container uses `***`, the rest use `---` (prettier's measured rule); `___`/`***` inputs are likewise reordered per this rule.
- Emphasis normalization (`*x*`→`_x_`, `__x__`→`**x**`) only does conservative pairing: opening marker must follow line start/whitespace/punctuation, and closing marker likewise; on mismatch keep original, no guessing.
- setext headings (`Title` + `=====`) and frontmatter are explicitly `Unsupported`, not silently rewritten.
- Scope is only JSON and Markdown; JS/TS returns `FormatError::Unsupported`, no half-finished implementation.
- 4 threads **3.32×** verified on a 24-core machine (`crates/trit-fmt/benches/threads.rs`); 8 threads 3.90×, further threads limited by memory bandwidth.
  Chunking is by **bytes**: by document count would squeeze an 84 KB large doc into one thread, measuring only 2.83×.
- Integration surface has only 4 hand-written JSONs (`crates/trit-wspace/mcp.example.json`, `examples/policy.json`, `jobs/example.json`, `.github/data-pipeline.json`); machine-generated baseline files (`scripts/*baseline*.json`) remain `json.dump` style and are not integrated — their diff against prettier style would be huge and needs a separate migration round.
- Parser works on bytes: invalid UTF-8 input is not strictly rejected; duplicate keys keep original order (consistent with prettier).
- Covers only prettier's default `printWidth=80`; `--width` and other options are not implemented.
- The 121× magnification in the small-doc row comes from fixed overhead (prettier initializes parser per doc, about 213 µs), not a real throughput ratio; the large-doc 8.7× is the comparable reading.

## Baseline File Migration (2026-11-28)

Ratchet ledger format unified to trit-fmt (= prettier style), and 7 added to the CI allowlist:

`scripts/ai_vendor_baseline.json`、`scripts/layers.json`、`scripts/module_budget_baseline.json`、
`scripts/claims_evidence_baseline.json`、`scripts/docs_hygiene_baseline.json`、
`scripts/test_surface_baseline.json`、`scripts/alloc_guard_allow.json`.

Write-back also synchronized to `indent=2` + forced LF (`newline="\n"`) — previously `indent=1` and Windows wrote CRLF, both of which made `--check` randomly red when switching platforms. The `merge=json-union` driver parses with `json.loads`, independent of line format, so rearrangement does not affect merging.

### The Only One Not Migrated (Structural Conflict, Keeps Original Format)

`scripts/privacy_scan_baseline.json` is not included: its `drive-path` is a **repeated short-string array**, trit-fmt's full scalar fill merges multiple elements onto one line, while `json.dump` always puts one element per line — the two would rewrite each other back and forth and could not both be stable. Migrating it requires first changing the data structure (dedupe or change key), which is a separate matter.