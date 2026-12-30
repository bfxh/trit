# Sync operations manual (`trit-immune sync`)

> One-liner for ops: **the primary's `serve` runs persistently, edge machines follow with `delta --watch`; use `pull` only for bidirectional merge.**
> Code locations: `crates/trit-immune/src/sync/tcp/` (transport), `crates/trit-immune/src/sync/frame.rs` (frame),
> `crates/trit-immune/src/bin/trit/sync.rs` (CLI).

## 1. Three roles

| Subcommand | Semantics | Who writes the ledger |
|---|---|---|
| `serve` | Persistent peer: receive frame, merge, reply frame | Writes when receiving a v1 full frame (adopt); **read-only** for v2 delta frames |
| `pull` | Bidirectional merge: both sides fill each other's gaps | Both sides write |
| `delta` | Pull only, never push: only fetch the peer's missing tail | Only the local side writes |

The criterion is not "which is faster", but **who is responsible for this ledger**: a primary that wants to accept others' entries uses `serve` + `pull`;
a read-only replica uses `serve` + `delta`.

## 2. Common commands

```bash
# 主库：密钥环认证 + 有界并发（最多 4 条连接同时在飞，合并段仍串行）
trit-immune sync serve 0.0.0.0:47000 --ring-file ring.txt --threads 4

# 边缘机：每 60s 拉一次差集，协议错误就停（退出码 3），连接类错误继续等
trit-immune sync delta 10.0.0.5:47000 --ring-file ring.txt --watch --interval 60

# 一次性补齐 / 双向合并
trit-immune sync delta 10.0.0.5:47000 --psk-file psk.hex
trit-immune sync pull  10.0.0.5:47000 --psk-file psk.hex --retry 5

# 只处理一个连接就退出（排障用）
trit-immune sync serve 127.0.0.1:47000 --once
```

`-f` selects the ledger (default current directory `repo.tritj`). `--psk-hex` and `--ring-file` are mutually exclusive; supplying both errors out directly.

## 3. Three auth tiers and key ring files

- **Plaintext** (no credentials): only for intranet or loopback; frames get no integrity check.
- **Single PSK** (`--psk-hex/--psk-file`): HMAC-SHA256, minimum key length 32 bytes; old frames fail verification during key rotation.
- **Key ring** (`--ring-file`): frames carry `KEYID\t<16 位 hex>` (first 8 bytes of `SHA-256("trit-immune/psk-id/v1" ‖ key)`,
  public and irreversible), signature verification selects the key by id, so old frames signed by retired keys still verify — the prerequisite for zero-downtime rotation.

The ring file is plain text, one key per line:

```
# primary 恰一行，retired 任意行
primary 6f1c…（64 位 hex）
retired 9a3d…（旧钥，只验不签）
```

`primary` is only for signing, `retired` only for verifying. Restart `serve` after changes (the ring file is read at startup).

## 4. Frame versions and watermarks

Two frame headers: `trit-immune-log v1` (full) and `trit-immune-log v2` (with watermark). v2 carries several lines after the `WRITER` line:

```
HAVE	<写者>:<条数>
```

Meaning "I have the first n entries of that writer". The server replies with only the difference; reporting only a watermark without entries is a probe (the first frame of `delta`).
**Watermarks use entry counts, not HLC**: HLC's `counter` increments within the same millisecond and resets across milliseconds, so it is not monotonic per writer; while each writer's entries
in any replica form a prefix (whole-transfer, merge-union, append-only), so "first n entries" is the same set in any replica.

Compatibility behavior:

- Peer only understands v1 (old `serve`) → replies with a full canonical log; `delta` still merges correctly, just wastes bandwidth.
- Peer doesn't understand v2 frame header → disconnects directly; switch to `pull`.
- `HAVE` lines are inside the HMAC coverage (`sign_frame` in `src/sync/keys.rs`); tampering with the watermark necessarily fails `HMAC 校验失败`.

## 5. PSK rotation (three stages, don't skip)

Switching directly with one key makes both ends reject each other, because frames don't say which key they used (that's exactly what `KeyRing` solves). With a ring, go in three stages:

1. **Both ends enter mixed state**: local `new(旧).retire(新)`, peer `new(新).retire(旧)` — either side can switch first and converge.
2. **Observe for one window**: logs no longer contain `密钥 id 不在环上`, and the red light when `--retry` is exhausted disappears.
3. **Finish**: both ends switch to `new(新)`, remove the old key from `retired`; the old key can never verify again, equivalent to revocation.

`delta` is unaffected during rotation: watermarks and auth are orthogonal layers, `KEYID`/`HAVE` each have fixed positions in the frame.

## 6. Troubleshooting table

| Symptom | Exit code | Most likely | Check first |
|---|---|---|---|
| `HMAC 校验失败` | 3 | PSK/ring mismatch between ends | Whether both ring files' `primary` is the same key |
| `密钥 id 不在环上：…` | 3 | Peer used a key not registered locally | Whether that `KEYID` should enter `retired` |
| `adopt 拒绝` / "log shorter than local" | 3 | Peer returned a shorter log (empty ledger, truncated, wrong `-f`) | Peer ledger line count and `-f` path |
| Whole log transferred every round | 0 | Peer doesn't understand v2 | Peer version; or switch to `pull` |
| Connection refused / timeout | 1 | Primary not running, wrong port, firewall | Primary process and listen address |
| Second round still transfers entries | 0 | Watermark not taking effect (peer took v1 branch) | Frame version reported by peer `serve` |

Exit code convention: `0` success; `1` runtime failure (incl. `--retry` exhausted); `3` non-retryable (protocol/verification/adopt rejection).
For exit code `3` handling see the last row of the §6 troubleshooting table: change key, change address, change `-f`; resending the same request just gets another `3`.

## 7. Boundaries (don't expect these)

- `delta` **pulls only, never pushes**: the server won't write its ledger just because it received your frame. To push use `pull`.
- Watermarks compare counts only, not content: same count but different content on both sides (possible only if PSK is compromised) is invisible at this layer, covered by `adopt`'s
  monotonicity guard and merge replay.
- `--watch` has no graceful SIGINT exit: at the end of each round the ledger is already on disk, so killing the process leaves no half state, but no closing log either.
- No compression, no dedup: the log only grows, which is what makes the "prefix" property hold.
- Concurrency is bounded only at the connection dimension (`--threads N`); the merge section is still serial (single ledger writer).
- A single connection error (illegal frame, verification failure, timeout) only logs one line and continues serving, in both serial and concurrent modes; one bad peer can't take down the persistent `serve`.
- **Plaintext mode listen address**: with no credentials, `serve` uses `Mode::Open` and listens on whatever address the caller passes (including `0.0.0.0`); this is for trusted intranet or loopback use, pair with `--psk-hex/--psk-file` or `--ring-file` when listening externally (see §3).

## 8. Related tests

- `crates/trit-immune/tests/delta_sync.rs`: only sends the tail, second round 0 entries, pull-only, converges to the same ledger as full `pull`.
- `crates/trit-immune/tests/delta_auth.rs`: under a key ring delta still sends only the tail; tampering with the `HAVE` number fails verification (`HMAC 校验失败`).
- `crates/trit-immune/tests/delta_parallel.rs`: three clients pulling concurrently (`--threads` bounded concurrency), each converges in two rounds,
  server ledger byte-for-byte unchanged.
- `crates/trit-immune/tests/rotation_tcp.rs`: both ends still converge under rotation mixed state.