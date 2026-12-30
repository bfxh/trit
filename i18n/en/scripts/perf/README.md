# Performance and runtime verification scripts

These scripts produce the performance numbers cited in `docs/plans/` and review records, and **all are reproducible**:
same machine, same binary, same script-generated dataset.

## Prerequisites

```bash
# 服务端要带 tritdb-pgwire（自研只读 pgwire）与 tritdb-cas
cargo build --release --features tritdb-pgwire,tritdb-cas -p trit-orch

# 可选：Node 客户端
node --version
```

> **Note**: `cargo test` rebuilds `target/debug/trit-orch.exe` with **default features**,
> overwriting the feature-enabled binary. For long stress runs, copy the binary to a separate path and point `--bin` at it,
> otherwise you'll see "trace serve needs feature tritdb-pgwire compiled in" and then the connection is refused.

## Scripts

| Script | What it measures | Typical command |
|---|---|---|
| `matrix.py` | Latency percentiles p50/p95/p99/**p999** + write amplification (WAL / SQLite) | `python scripts/perf/matrix.py --sizes 1000,10000 --queries 50000` |
| `scale.py` | Concurrency ladder (8/32/64 connections) QPS, percentiles, RSS | `python scripts/perf/scale.py --clients 8,32,64 --seconds 30` |
| `soak.py` | Long soak + RSS sampling (slow growth?), p9999, RSS slope (KB/min) | `python scripts/perf/soak.py --duration 3600 --clients 8 --interval 30` |
| `deep.py` | Large payload (default 2000 rows × 10KB) + complex SQL percentiles | `python scripts/perf/deep.py --rows 2000 --payload 10000 --rounds 500` |
| `node_client.js` | Non-Python client (Node handwritten pg protocol) | `node scripts/perf/node_client.js --clients 8 --seconds 30` |

Shared piece `pg_client.py`: minimal pg protocol client (startup + simple query `Q`), RSS sampling,
percentile calculation, `append`/`sync` preparation. **Depends only on the Python standard library**.

## Methodology (must know before reading numbers)

- Latencies are all **warm** (server already started, page cache warmed), excluding cold start.
- `matrix.py` / `deep.py` are **1 connection serial**; `scale.py` is single-process multi-threaded;
  `node_client.js` is a single-process Node event loop.
- Client language significantly affects throughput: Python multi-threading is limited by the GIL; Node reaches 49k QPS with 8 connections.
  **Do not treat Python throughput as the server ceiling**.
- Write amplification = physical bytes / logical event JSON bytes. WAL side about 2.07× (append log + record header/CRC),
  SQLite materialized side about 0.31–0.35× (structured columns, JSON field names removed).
- `sync` is a batched transaction (groups of 64 INSERTs), not one fsync per event;
  `append_step` does one `sync_all` per event (hence only ~600 e/s in the library benchmark).

## Reference readings (local machine: Intel Core Ultra 7 270K Plus, 24 cores, 15.4 GB, SSD, Windows 11)

| Scenario | Result |
|---|---|
| `matrix.py --sizes 1000,10000` | ~16k QPS; p50 0.054ms, p999 0.61ms; write amplification 2.07× / 0.31–0.35× |
| `scale.py --clients 64` (Python) | 24,655 QPS (GIL-limited) |
| `node_client.js --clients 8` | 48,939 QPS, p999 0.596ms |
| `soak.py --duration 120` | 3.97M requests, 0 failures, RSS 8876 → 8828 KB |
| `soak.py --duration 3600` | **113.5M requests, 0 failures**, qps 31,417; p50 0.241ms / p99 0.496ms / p999 0.726ms; RSS 8864 → 2800 KB (peak 8864, 120 samples, no slow growth) |
| `soak.py --duration 180` | 8.41M requests, 0 failures, qps 46,681; p50 0.079ms / p99 0.149ms / p999 0.426ms / **p9999 0.553ms**; RSS 8416 → 8368 KB, slope **-10.7 KB/min** (36 samples) |
| `deep.py --rows 2000 --payload 10000` | point lookup 0.1ms; full table scan 2–4ms |

## Known boundaries (don't treat untested as tested)

- **Slow disk**: local machine only has SSD; `append_step` and write amplification on HDD/network storage untested.
- **Cross-machine network**: only tested same-machine LAN address (no significant difference from loopback); real cross-machine untested.
- **Complex SQL**: only covers `count(*)`, `WHERE`, `GROUP BY`, `ORDER BY`, `LIMIT`;
  no JOIN, subquery, window functions.
- **RSS slope methodology**: difference of means between the trailing window and the first 10-minute window divided by the middle duration (KB/min);
  window takes `600 / --interval` samples; if fewer than 2 samples in either segment, report "insufficient samples", do not guess.
  The old `--duration 3600` record only has p999; p9999 and slope need a rerun.
- **Hour-scale RSS**: measured 2026-11-23 with `soak.py --duration 3600` (8 concurrent, 3613s): 113.5M requests 0 failures, RSS 8864 → 2800 KB, no slow growth.
- Server is **read-only** pgwire: write statements return `0A000`, and the extended query protocol (Parse/Bind/Execute) is unsupported.