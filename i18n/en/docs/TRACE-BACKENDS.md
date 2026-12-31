# Trace backends: JSONL or trit-db (optional)

`trit-orch` uses JSONL trace storage by default (`TraceEventStore`). Starting this round, you can also
choose to store trace events in [trit-db](https://github.com/bfxh/trit-db)'s `tritdb-txn`
WAL: events and metadata commit in the same transaction, no more cross-sidecar half-commits of log/watermark/anchor.

## How to choose

Default (feature not enabled):

```toml
trit-orch = "..."          # 使用 TraceEventStore（JSONL + 哈希链 + 锚点）
```

Enable the trit-db backend:

```toml
trit-orch = { version = "...", features = ["tritdb"] }
```

```rust
use trit_orch::tritdb_backend::TritDbTraceStore;
use trit_orch::{TraceEvent, TraceEventKind};

let store = TritDbTraceStore::open("trace.wal")?;
store.append(&TraceEvent::new("t", 1, TraceEventKind::TaskSelected, "c", 100))?;
let events = store.load()?;
# Ok::<(), trit_orch::Error>(())
```

When metadata HMAC (external anchor) is needed:

```rust
let store = TritDbTraceStore::with_anchor("trace.wal", b"host-key")?;
```

## CLI

```bash
# JSONL（默认）
printf '{"action":"append","path":"trace.jsonl","events":[...]}' | trit-orch trace --trace-backend jsonl
printf '{"action":"load","path":"trace.jsonl"}' | trit-orch trace --trace-backend jsonl
printf '{"action":"check","path":"trace.jsonl","trace_id":"t"}' | trit-orch trace --trace-backend jsonl

# trit-db（features = ["tritdb"]）
printf '{"action":"append","path":"trace.wal","events":[...]}' | trit-orch trace --trace-backend tritdb

# SQL 查询（features = ["tritdb-sql"]）
printf '{"action":"sql","path":"trace.wal","sql":"SELECT kind, count(*) FROM trit_trace GROUP BY kind"}' \
  | trit-orch trace --trace-backend tritdb

# 物化到独立 SQLite（features = ["tritdb-sql"]）：<wal>.sqlite，可与写入方并发
printf '{"action":"sync","path":"trace.wal"}' \
  | trit-orch trace --trace-backend tritdb

# pgwire 远程查询（features = ["tritdb-pgwire"]）
printf '{"action":"serve","path":"trace.wal","listen":"127.0.0.1:5433"}' \
  | trit-orch trace --trace-backend tritdb

# CAS 链压缩（features = ["tritdb-cas"]）：N 层压成单层，旧 head 记到
# <cas_root>/trit-trace.compacted
printf '{"action":"compact","path":"trace.wal","cas_root":"cas"}'   | trit-orch trace --trace-backend tritdb

# 物化表 GC（features = ["tritdb-sql"]）：保留最近 N 条，--trace-keep-last 覆盖
printf '{"action":"gc","path":"trace.wal"}'   | trit-orch trace --trace-backend tritdb --trace-keep-last 10000

# CAS 快照/恢复（features = ["tritdb-cas"]）
printf '{"action":"snapshot","path":"trace.wal","cas_root":"cas"}' \
  | trit-orch trace --trace-backend tritdb
printf '{"action":"restore","path":"trace.wal","cas_root":"cas","head":"<manifest-hex>"}' \
  | trit-orch trace --trace-backend tritdb
```

`path` can also be overridden by `--trace-path <path>`. `trace` actions:
`append` / `load` / `check` / `sql` / `snapshot` / `restore` / `serve` / `sync` / `compact` / `gc`.

## SQL materialization and remote query

- `tritdb-sql`: events are first incrementally materialized into `trit_trace` by `chain_seq` (each trace records a watermark,
  only newer rows inserted), then queried; repeated queries don't reinsert, events are read once.
- `trace sync`: incrementally materializes events into a **separate SQLite** (`<wal>.sqlite`, `trit_trace` table).
  Reading the trace WAL holds the lock only briefly, writing the materialized table uses SQLite's own lock, so it can run concurrently with trace writers;
  watermark is `max(chain_seq)`, repeated execution doesn't reinsert.
- `gc` keeps the most recent N by `chain_seq` (default 10000): **never deletes the row with the maximum `chain_seq`**
  — otherwise `sync`'s watermark would regress and reinsert deleted rows.
- `tritdb-pgwire`: if `trace serve` finds `<wal>.sqlite` (the product of `trace sync`),
  it uses the **self-built read-only pgwire service** to query SQLite directly — never touching the trace WAL, so during service
  you can still `append` traces and run `trace sync`, and clients see new rows immediately (measured 3 → 4). Query surface reproduced by
  `cargo test -p trit-orch --test cli_trace_tritdb`: simple query (`Q`) and extended query
  (Parse/Describe/Bind/Execute/Close/Sync, `$n` placeholders converted to SQLite `?n`), read-only,
  no auth/TLS (`SSLRequest` replies `N`); COPY not covered by `cli_trace_tritdb`.
- Without an SQLite materialized DB, `trace serve` falls back to reading the trace WAL directly: materializes once at startup, the serving
  process holds an exclusive WAL lock continuously, during which that WAL can't be written (`trace sync` also rejected).

## CAS snapshot and anchor chain

- `snapshot` is **incremental**: the manifest only records change entries relative to the previous anchor, deletions marked with
  `!del:<key>` (value fixed to `Hash::of(b"trit-trace:deleted")`); when WAL content is unchanged
  no new layer is written, returned `parent` is `None`. Chunk layers are content-addressed, identical values aren't stored
  twice. New head is atomically written to `cas_root/trit-trace.anchor`; when `TRIT_TRACE_CAS_KEY` is set the anchor
  carries HMAC-SHA256, verified on read.
- `restore` takes head from anchor when `head` is not given; when `head` is given and a key is set it must match the anchor,
  otherwise `trace_anchor_mismatch`. Before restoring, `verify_chain` verifies the entire manifest chain,
  then along `parent` merges layers into a complete snapshot (child overrides parent, tombstones remove keys), finally
  modifies the WAL in a single transaction. Old full manifests can also be merged along the chain (later layers override earlier).
- `compact` compresses the chain containing `head` into a single layer (new manifest, `parent=None`), and appends
  `<unix 秒> <旧 head>` to `<cas_root>/trit-trace.compacted`; old manifests remain in CAS chunks,
  restorable manually from this record. If already single-layer, does nothing (idempotent).

## Division of labor between the two backends

| Capability | `TraceEventStore` (JSONL) | `TritDbTraceStore` (trit-db) |
|---|---|---|
| Storage form | One JSON per line + sidecar | KV in `tritdb-txn` WAL |
| Atomicity | Best-effort rollback of log + anchor/watermark | Events + metadata in same transaction |
| Cross-process write | `.lock` file (advisory) | `tritdb-txn` single-writer WAL |
| Chain/digest | SHA-256 + `chain_seq` + optional anchor | Same fields; metadata HMAC optional |
| Old-format migration | Empty-digest auto migration | N/A (new backend starts from empty WAL) |
| Suitable for | Single-machine files, readable/copyable audit artifacts | Hosts needing transactions/recovery/WAL |

## Boundaries

- `tritdb-*` dependencies are **vendored** into the repo (`third_party/trit-db`, pinned rev `aca71888`,
  MIT OR Apache-2.0); `crates/trit-orch/Cargo.toml` uses a `path` reference, so
  `cargo build --offline` needs no network or git credentials. Update vendor with
  `scripts/vendor-tritdb.sh <rev>` (see `third_party/trit-db/README.md`).
- **anchor can be rolled back**: when `TRIT_TRACE_CAS_KEY` is not set the anchor has no integrity protection,
  someone who can modify files can point `trit-trace.anchor` back to an old manifest head, and `restore` will
  restore from the old head — this is the boundary of "only defending against attackers who modify database files", not a bug. With the key set,
  modifying anchor is caught by HMAC, but the host holding the key can still rewrite. To resist rollback, place
  anchor where the attacker can't write, or anchor cross-system via external KMS/transparency log.
- `TritDbTraceStore`'s `load` recomputes content digests and verifies each trace's write order and metadata;
  metadata HMAC only defends against attackers who "modify database files"; a host with the key can still rewrite.
- The self-built read-only SQLite service doesn't implement auth or TLS: `TRIT_PG_PASSWORD` / `TRIT_PG_TLS_CERT`
  only apply to the old "fallback direct trace WAL" path. For auth, use the old path or do it at a front proxy.
- mTLS is currently **not enforceable**: with `TRIT_PG_TLS_CLIENT_CA` set the server requests a client certificate, but
  `tritdb-pgwire`'s verifier treats client certificates as "optional" — measured connecting without a cert, with a non-CA-issued cert,
  and with a revoked cert all succeed (client cert not even requested), so CRL/OCSP can't serve as admission control.
  To enforce client certs you must change the vendored verifier or build another service.
- Both backends rest on a "trusted host" model; executor/model self-reporting issues are still handled by the finish gate's
  `Receipt` provenance.

## Verification

```bash
cargo test -p trit-orch --features tritdb --test trace_tritdb
cargo test --offline -p trit-orch --features tritdb-pgwire --lib
cargo test --offline -p trit-orch --features tritdb-cas --test trace_cas
cargo test --offline -p trit-orch --features tritdb-sql --test trace_sql
```