# MCP performance readings: single evaluation, reference reuse, stdio concurrency

Date: 2026-12-09
Machine: Intel Core Ultra 7 270K Plus (24 logical cores), Windows, Rust 1.100.1, `--release`.
Reproduce: `cargo run -p trit-wspace --release --example mcp_bench`.

The benchmark fixture is deliberately small: a `[2, 32, 1]` network, 541 B WSP1, and a 512-sample oracle (4.6 KB JSON).
Absolute values vary by machine; the **ratios** are the conclusions worth preserving.

## 1. One evaluation replaces 5–6 forward passes

The old `wsp_verify` ran `outputs_of` separately for exact / loss / accuracy / mismatches / classification.
The benchmark compares 6 simulated full forward passes with the single forward pass of the new `eval::evaluate` (30 rounds,
including 3 warm-up rounds):

| Path | mean | p50 | p95 |
|---|---:|---:|---:|
| Old: 6 calls to `outputs_of` | 0.298 ms | 0.297 ms | 0.312 ms |
| New: 1 call to `evaluate` | 0.056 ms | 0.053 ms | 0.071 ms |

**5.33×**. Two independent release runs gave 5.33× / 5.67×, with the difference coming from machine load; conservatively record **5.3×**.
This is the ratio for pure forward plus derivation; end-to-end also depends on JSON serialization and oracle parsing, see the next section.

## 2. `artifact_ref` + `oracle_ref`

Same `wsp_verify` call, 30 rounds:

| Arguments | mean | p50 | p95 | Output token side |
|---|---:|---:|---:|---|
| Inline WSP1 + inline oracle | 0.274 ms | 0.263 ms | 0.328 ms | Resend 541 B + 4.6 KB each round |
| `artifact_ref` + `oracle_ref` | 0.107 ms | 0.103 ms | 0.130 ms | 22 + 22 characters per round |

**2.55×** latency (three consecutive runs gave 2.46× / 2.69× / 2.55×, conservatively record **2.4×**), and on the token side
it drops from about 5.2 KB to 44 characters. Cache hit readings: `w` 67 hits / 1 miss, `o` 66 hits / 1 miss
(including benchmark preparation calls).

These readings include the schema cache: `tools()` builds once with `OnceLock`, and `tools/call` goes through
`tool_schema(name)` to clone only the matched schema instead of rebuilding 22 schemas for every call;
usage statistics for `tools/list` reuse the preserialized `tools_json()`. On the same fixture, the `wsp_verify` reference path
was about 0.29 ms before the schema cache and about 0.10 ms after caching — this is a benefit shared by **all tool calls**,
not just `wsp_verify`.

Negative result: the artifact in this fixture is only 541 B, so parsing was not a major bottleneck to begin with; if the artifact were only a few dozen bytes,
1.6× would not hold, and the benefit would mainly be in tokens. Do not treat this ratio as an upper bound for all calls; the
spread across two runs also shows that a single reading cannot be treated as an SLA.

## 3. stdio concurrency

256 `tools/list` requests, each response about 26 KB (the full schema of 22 tools), for 6.7 MB of total output.
Worker counts for `serve_concurrent`:

| workers | Total time | Throughput | Relative to 1 worker |
|---:|---:|---:|---:|
| 1 | 65.9 ms | 3,883 req/s | 1.00× |
| 2 | 34.5 ms | 7,422 req/s | 1.91× |
| 4 | 21.4 ms | 11,985 req/s | 3.09× |
| 8 | 15.1 ms | 16,927 req/s | 4.36× |

Before the schema cache, 1 worker reached only 3,209 req/s (rebuilding 22 schemas per request); after caching, 1 worker
reached 3,883–4,817 req/s, so the multiplier for "8 workers relative to 1 worker" dropped from 5.1–5.3× to 3.1–4.4×;
**absolute throughput** is still on the order of 16,000–18,000 req/s. The multi-worker queue is now a bounded `sync_channel` (capacity
`workers * 2`), which backpressures the reader thread when reading outpaces workers; this trades a little throughput for a memory cap.
Eight workers are still not saturated (24 logical cores), but 16/32 were not tested; caches and metrics are shared locks, and real tool calls
(especially writes) are not pure reads like `tools/list`, so scaling will hit its ceiling sooner.

The 26 KB per `tools/list` response is schema size, not a typical call; this benchmark stresses line reading, JSON parsing,
serialization, and write locks, and does not represent the concurrency curve of `wsp_verify`.

## 4. Write concurrency and large artifacts

On the same Windows machine, `cargo run -p trit-wspace --release --example mcp_bench_write`.

`wsp_patch` write concurrency: 64 requests, small artifact `[2,32,1]`, each request calls `set_trit` for one coordinate,
with oracle off and inline artifacts disabled in the response:

| workers | Total time | Throughput |
|---:|---:|---:|
| 1 | 4.44 ms | 14,404 req/s |
| 2 | 2.90 ms | 22,074 req/s |
| 4 | 1.55 ms | 41,208 req/s |
| 8 | 1.33 ms | 47,983 req/s |

This is the in-memory patch path, not a write to disk; 64 samples is also a short run, so absolute values are only for comparing worker counts
and tracking future regressions.

Large artifact: `[1, 2048, 2048]` network, WSP1 8,409,186 B (8.4 MB), `wsp_read`
only parses and round-trips the structure, with inline artifacts off, 13 calls (3 warm-up):

| p50 | p95 | p50 throughput |
|---:|---:|---:|
| 285.5 ms | 288.5 ms | 29.5 MB/s |

The bottleneck for the large-artifact path shifts from schema validation to WSP1 parsing and state hashing; a single 8.4 MB call
takes nearly 0.3 s, so callers should reuse via `artifact_ref` rather than pasting the whole text again every round.

RSS was sampled out-of-process every 50 ms with `Get-Process WorkingSet64`: peak 97.7 MB while running the full example.
This is the process peak including the 8.4 MB artifact and temporary allocations for constructing 4M weights, not steady-state net memory; cross-process/
network and disk writes were not tested.

## 5. Conclusions

- The core verification cost drops from "5–6 forward passes" to "1", which is the source of the 5.3–5.7×;
- Reference reuse gives 2.4–2.7× for medium artifacts plus a two-orders-of-magnitude reduction in input tokens;
- Schema caching avoids building 22 schemas per `tools/call` and also saves one 26 KB serialization for `tools/list`;
- The stdio worker pool reaches an absolute 16–18k req/s on pure-read workloads, with a relative speedup of 3.1–4.4×; write workloads need separate measurement;
- None of these three change result semantics: a reference miss reparses from scratch, and verification blocks are still computed from the same artifact.

Not tested: cross-process/network transport, disk writes. Write concurrency, the 8.4 MB large artifact, and process peak RSS have been added in
the local `mcp_bench_write`; these readings still cannot be extrapolated to disk or remote transport.