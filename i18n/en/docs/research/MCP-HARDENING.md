# MCP hardening: verification, error surface, references, metrics and concurrency

Date: 2026-12-09
Scope: `crates/trit-wspace`'s `mcp` / `mcp_tools` / `eval` / `cli`.

## Why change

The old tool surface worked, but shifted cost to callers:

- Re-paste the whole WSP1 on every call, server re-parses each time; the model repeatedly pays tokens for the same artifact.
- `wsp_verify` runs a forward pass each for exact / loss / accuracy / mismatches / classification,
  5–6 full inferences on the same oracle.
- Parameter schema only appears in `tools/list`, **not validated** at runtime; wrong field names from the model fall into vague errors.
- Failures are a whole paragraph of Chinese; the model can only guess missing argument, shape mismatch or expired reference.
- Write tools have no unified "does it hold after change" result; some branches compute their own `verify` with inconsistent fields.
- No latency, error-rate, output-size metrics; stdio handles only one request at a time.

This version splits "verification" into composable levels and fills in the model/agent-facing protocol surface; speed is a by-product,
not the only goal.

## Verification system (six layers)

### 1. Input contract

`tools/list`'s `inputSchema` enforces at runtime a JSON Schema subset:
`type` / `required` / `properties` / `additionalProperties` / `items` / `enum` /
`minimum` / `maximum` / `exclusiveMaximum` / `minLength` / `maxLength` /
`minItems` / `maxItems` / `uniqueItems`.

Extra cross-field checks:

- `artifact` and `path` mutually exclusive;
- `oracle` and `oracle_ref` mutually exclusive (giving both is rejected directly, no implicit "ref takes priority" convention);
- `artifact` cannot be empty string;
- All schemas have `additionalProperties: false`, unknown fields report
  `invalid_arguments`, `details.violations` gives `path / expected / got / message` (at most 8).

This is a **subset**, not full JSON Schema: does not cover `oneOf` / `pattern` / nested combinations. Enough for this repo's
22 tools; when adding tools, sync the supported set in `validate.rs`.

### 2. State gate

Write tools accept `expect_state` (16-bit state). Before patching, compare against artifact state; mismatch rejects directly,
error code `state_mismatch`, hint to `wsp_read` again. This guards "model continues patching an old artifact" dirty writes.

`expect_state` is optional; if omitted there is no such protection. `verify=strict` does not add it automatically — the state gate
requires the caller to explicitly commit to the old state.

### 3. Structural verification (always on for all writes)

`mcp::verify::mutation` does for every write tool:

- Output text can be re-parsed by `from_wsp` (WSP1 self-consistent);
- arch same as before patch (tools may not secretly change shape);
- Non-rollback branches state must change (avoid "nothing happened" counted as success);
- When `rolled_back=true`, output state must equal pre-patch (rollback is bit-wise restoration);
- Read-only tools go through `read_integrity`: WSP1 round-trip + state consistent.

Structural verification failure is `verification_failed`, not an ordinary argument error; it means tool implementation or input artifact has a problem.

### 4. Behavioral verification (only when oracle present)

`eval::evaluate(net, oracle)` derives from **one** `outputs_of`:

- `outputs`, `mismatches`, `loss`, `accuracy`;
- behavioral signature (per-sample output hash, for cross-call comparison);
- confusion matrix / classification readings.

The `verification` block always contains:

```json
{
  "level": "structural|behavioral",
  "ok": true,
  "checks": [{"name": "oracle_valid", "ok": true, "detail": "..."}],
  "oracle": {...},
  "metrics": {"loss": 0, "exact": true, "accuracy": 1.0},
  "warnings": []
}
```

`ok` **is not "got readings"** but "verification passed", only `true` when all of:

- `oracle_valid`: no contradictory labels;
- `sample_sufficient`: exhaustive domain, or at least 8 samples;
- `behavior_exact`: `loss = 0` (not "accuracy very high");
- `holdout_gap`: when holdout exists gap ≤ 0.05.

This rule is pinned directly by contract test `verification_refuses_to_call_mismatch_ok`: XOR network with
AND oracle gives `exact=false`, `verification.ok=false`, no "verification block exists but behavior is wrong".
`wsp_repair`'s `found=false` is likewise `ok=false`; not finding a patch is not confirmed repair.
`wsp_rebase`'s `rejected=true` means conflict wholly abandoned, target unchanged, `ok=true` but explicitly with
`rejected=true`, do not read it as "replay succeeded".

`verify` policies:

- `auto` (default): behavioral if oracle given, structural otherwise;
- `structural`: force structural only, explicitly tell caller "no behavioral verification done";
- `behavioral`: must give oracle, else `missing_oracle`; returns report, does not turn `ok=false` into hard error;
- `strict`: must give oracle; auto-adds `require_after=true`; `verification.ok=false` returns
  `verification_failed` directly, `details` carries full `checks`, no silent success.

`auto` default is not "strong verification" but "not pretending strong verification": without oracle `level=structural`,
`warnings` explicitly says "no behavioral verification". An agent wanting closure must explicitly give oracle or use `strict`.

### 5. oracle self-audit

`eval::audit` checks the oracle itself on top of behavioral verification:

- Duplicate inputs, contradictory labels for same input;
- Domain identification: `boolean` / `ternary` / `explicit`, domain size, coverage, whether exhaustive;
- Class distribution, majority-class baseline, 95% Wilson interval;
- Fixed 25% holdout (`index % 4 == 3`) and train/holdout gap;
- `verdict`: `invalid` / `complete` / `exhaustive-fail` / `sampled-pass` /
  `sampled-fail` / `weak`.

It does not "prove correctness", only lays out "is this oracle qualified to conclude". Several explicit boundaries:

- When oracle > 200k samples, skips per-input dedup, marks `deduplicated=false`;
- Holdout is **deterministic index**, not random split; on small samples gap may be overly optimistic or pessimistic;
- `sampled-pass` holds only for the sampled domain, cannot extrapolate to the whole input space.

### 6. References and provenance

`artifact_ref` / `oracle_ref` are in-process LRU references (default 32 entries / 64 MiB;
`TRIT_MCP_CACHE=0` disables, byte cap via `TRIT_MCP_CACHE_BYTES`):

- `w:` + 16-bit FNV + 4-bit length; `o:` isomorphic, type prefix prevents cross-type collision;
- Text compared byte by byte, fingerprint collision degrades to miss, never returns wrong artifact;
- Byte cap evicts old entries first; when a single text exceeds `TRIT_MCP_CACHE_BYTES` it is still kept,
  ensuring the just-returned reference is usable, `bytes` briefly exceeds cap then;
- Expired reference → `unknown_ref`, hint to pass text instead;
- Cache does not change stateless semantics: recomputing with same text gives same result.

References save tokens and parsing, not correctness; after server restart all old references expire.

## Model / agent-facing protocol surface

### initialize

`initialize` returns `instructions` (Chinese operation guide): read before write, reuse `artifact_ref` /
`oracle_ref`, `expect_state`, verification levels, token budget, error-code branches. The model reads once at session start,
no need to repeat system prompt every round.

Protocol versions accepted: `2024-11-05` and `2025-06-18`; request with uncovered version falls back to default version, no error.

### tools/list

Every tool has:

- `title`: short human-readable name;
- `annotations`: `readOnlyHint` / `destructiveHint=false` / `idempotentHint` /
  `openWorldHint=false`;
- `inputSchema.additionalProperties=false`;
- Numeric bounds, `enum` (e.g. `depth: [1,2,3]`).

Write tools uniformly carry `verify` / `expect_state` / `inline_artifact`; tools with oracle uniformly carry
`oracle_ref`, and `oracle` removed from `required` — the either-or is decided at runtime.

### Error surface

Error line format:

```json
{"error":{"code":"invalid_arguments","message":"...","hint":"...","retryable":true,
          "details":{"violations":[...]}}}
```

Stable error codes: `unknown_tool` / `missing_argument` / `missing_oracle` /
`invalid_arguments` / `out_of_range` / `shape_mismatch` / `too_large` /
`path_denied` / `unsupported` / `unknown_ref` / `state_mismatch` / `conflict` /
`verification_failed` / `tool_failed`.

`retryable` means "is immediate retry after changing arguments meaningful", not "server will retry automatically".

### Output budget

`_meta.usage` gives `bytes` and `tokens_est` (ASCII 4 chars / token, non-ASCII 1 char / token).
Producing tools accept `inline_artifact=false`; above `TRIT_MCP_MAX_INLINE_BYTES` (default 256 KiB)
auto-removes inline fields, keeps `artifact_ref`, `artifact_bytes`, `artifact_omitted=true` and a hint.

This is a **rough estimate**, not tokenizer exact; used to compare which of two calls is costlier, not billing.

### wsp_stats

Returns:

- `server` / `protocol` / `protocol_versions` / `tools`;
- `metrics`: request count, notification count, parse failures, current/peak concurrency, per-tool calls/errors/error_rate,
  p50/mean/max/p95, 8 latency buckets, output bytes/tokens;
- `cache` / `oracle_cache`: entries/capacity/bytes/byte_capacity/hits/misses/hit_rate;
- `config`: `max_inline_bytes` / `cache` / `verify`.

Latency bucket boundaries: 0.1 / 1 / 5 / 20 / 100 / 500 / 2000 / +inf ms; p50/p95 take bucket upper bounds,
for spotting order-of-magnitude degradation, not SLA exact quantiles. Sub-millisecond calls fall in the 0.1 ms bucket.

## Concurrency

`serve_concurrent(reader, writer, workers)`:

- Main thread reads lines → bounded channel → worker pool `dispatch` → write lock serial output;
- Each response is still a complete JSON-RPC line; **responses may be out of order**, client must pair by `id`;
- `workers < 2` degrades to sequential `serve`;
- Single-line cap 32 MiB: `fill_buf` collects in bounded chunks, after exceeding continues consuming to newline without keeping bytes,
  returns JSON-RPC error instead of OOM; worker queue is bounded `sync_channel`, backpressures read thread when workers lag.

CLI: `trit-wspace mcp --concurrency N`, or `TRIT_MCP_CONCURRENCY=N`. `--concurrency`
takes priority; worker cap 64, avoiding misconfig opening thousands of threads.

Concurrency improves throughput, not per-call latency; `wsp_stats.metrics.p95_ms` is per-call latency,
`max_in_flight` is the concurrency peak. Write cache/metrics both lock, small cache capacity makes lock contention the ceiling.

## Negative results and boundaries

- Reference reuse has limited gain on **small artifacts**: `wsp_verify` with 541 B artifact + 4.6 KB oracle after schema
  cache drops from 0.28 ms to 0.10 ms (2.4–2.7×); before schema cache 0.47→0.29 ms (1.6–1.9×).
  When artifact is only tens of bytes parsing was not the bottleneck anyway; token saving still holds, but do not claim "any call twice as fast".
  Schema cache gain belongs to all tool calls, do not credit it all to references.
- `tools/call` schema lookup and `tools/list` serialization use in-process `OnceLock` cache:
  each call only clones the matched schema, `tools/list` usage no longer re-serializes 26 KB.
  Pure CPU/allocation optimization, does not change tool list content.
- `wsp_verify` single-forward rework is 5.3–5.7× (same 512-sample oracle, two release runs),
  the upper bound of removing duplicate forwards; real end-to-end also affected by JSON serialization, oracle parsing.
- Concurrency benchmark `tools/list` response 26 KB/item, 256 items output 6.7 MB; that is transport/serialization stress,
  not representative of real tool-call distribution.
- oracle audit does not do full semantic proof; `sampled-pass` is not "correct for all inputs".
- Cache is in-process, no persistence, no cross-process sharing; multiple clients each have one.
- stdio is a local trust boundary: `--root` restricts file reads, but no authentication/encryption; do not expose to untrusted network.
- Did not implement MCP's `resources` / `prompts` / `sampling`, only tools.

## Acceptance

```bash
cargo test -p trit-wspace
cargo test -p trit-wspace --test mcp
cargo run -p trit-wspace --release --example mcp_bench
```

Contract tests cover: schema rejects unknown/mutually exclusive arguments, `artifact_ref` round-trip and cache hit, `oracle_ref`
reuse, `unknown_ref`, `expect_state` interception, strict missing oracle, structural/behavioral verification,
`inline_artifact=false` omission, initialize guide and annotations, JSON-RPC parse error,
4-worker concurrency 16 requests all returned by id.