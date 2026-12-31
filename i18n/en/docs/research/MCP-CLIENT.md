# MCP integration: client configuration and real-process smoke test

Date: 2026-12-13
Scope: `crates/trit-wspace/src/cli/cli_mcp.rs`, `scripts/mcp_smoke.py`, and `mcp smoke (stdio client)` in `.github/workflows/ci.yml`.

## Why this layer is still needed

`tests/mcp_contract.rs` calls `Mcp::dispatch` directly, testing the **service object**. The pitfalls clients actually hit are at the
**process boundary**: one log line mixed into stdout breaks the whole session; some clients reject a session that does not send
`notifications/initialized` after `initialize`; concurrent mode returns out-of-order responses, and a mismatched `id` crosses conversations.
These can only be verified on a real child process.

## 1. Client configuration

`trit-wspace mcp --print-config` directly prints a paste-ready config block: `command` is the absolute path of the current executable,
`--root` is canonicalized to an absolute path (`--root .` does not remain as-is in the config), and Windows's
`\\?\` verbatim prefix is stripped. Wide roots (`/`, drive roots, home directory) are rejected here already — printing a config
pointing at the home directory would only defer "reject at startup" until after the user has pasted it.

```
trit-wspace mcp --print-config --root /path/to/repo
```

Output (`serde_json` pretty, keys in lexicographic order; `config_shape_is_stable` pins key names and `args` order):

```json
{
  "mcpServers": {
    "trit-wspace": {
      "args": ["mcp", "--root", "/path/to/repo", "--concurrency", "4"],
      "command": "/path/to/repo/target/release/trit-wspace"
    }
  }
}
```

For Claude Desktop put it under `mcpServers` in `claude_desktop_config.json`, for Cursor put it in
`.cursor/mcp.json`; any other client that understands the `mcpServers` shape can use it.

`--root` determines where the `path` argument can read: the tool surface treats `--root` as a boundary and returns `path_denied` on escapes.
**Do not** point `--root` at `/` or the user's home directory — the server rejects it at startup with `refuse_wide_default_root`;
the rationale and allowlist rules are in `docs/research/MCP-HARDENING.md`.

Environment variables do not need to be written into the config; to tune, set `TRIT_MCP_CONCURRENCY` /
`TRIT_MCP_CACHE_BYTES` / `TRIT_MCP_MAX_INLINE_BYTES`, with lower priority than command-line arguments.

## 2. Smoke script

```
cargo build -p trit-wspace            # 或 --release
python scripts/mcp_smoke.py           # 自动找 target/{release,debug}/trit-wspace[.exe]
python scripts/mcp_smoke.py --bin /path/to/trit-wspace --timeout 60
```

The script carries its own 2-2-1 network fixture (assembled in Python according to `codec.rs`'s WSP1 syntax, with the FNV-1a 64
checksum computed on the spot), so it does not depend on any binary fixture file in the repo. It runs ten checks:

| # | Check | Expected |
| --- | --- | --- |
| 1 | `initialize` | Returns protocol version, `serverInfo.name == "trit-wspace"`, and `instructions` contains `artifact_ref` and `expect_state` |
| 2 | `notifications/initialized` | No reply (the next response still belongs to the next request) |
| 3 | `tools/list` | 22 tools, each with `additionalProperties: false` and boolean `annotations.openWorldHint` |
| 4 | `wsp_read` | Returns an `artifact_ref` with `w:` prefix and a 16-character `state` |
| 5 | `wsp_patch verify=strict` without oracle | `isError: true` + `missing_oracle` |
| 6 | `wsp_patch` with stale `expect_state` | `isError: true` + `state_mismatch` |
| 7 | `wsp_patch` with correct `expect_state` | `verification.ok: true`, `level: structural`, and `state` changed |
| 8 | `wsp_stats` | `metrics.requests` accumulates, `tools == 22` |
| 9 | 8 `tools/list` requests under `--concurrency 4` | 100–107 all answered exactly once, no duplicates, no missing |
| 10 | stdout throughout | Every line is JSON with `jsonrpc: "2.0"`, no log pollution |

Local run (Windows, `target/debug`) actual output:

```
initialize: 2025-06-18
tools/list: 22 个工具，annotations 齐全
read / strict / expect_state / patch / stats: 通过
concurrency 4 × 8 请求: id 全部配对
mcp smoke: ok
```

Behavioral verification (exact / loss with oracle) is not at this layer: the script does not reimplement ternary forward, avoiding
two implementations diverging with no way to tell which is right. That path is guarded by `tests/mcp_contract.rs`'s
`verification_reports_exact_with_oracle`; the smoke test here only pins the error surface of "a missing oracle is blocked".

## 3. CI

The `mcp smoke (stdio client)` job in `ci.yml`: runs `cargo build -p trit-wspace --locked`, then the
same script. It runs only on ubuntu, not the three-OS matrix — the smoke test verifies the protocol surface, while cross-platform differences
are covered by the `fmt + clippy + test` matrix.

`scripts/self_update.py`'s `GATE_EXEMPT` registers `mcp_smoke.py`: it needs a built binary to
produce readings, cannot run with zero arguments in an isolated copy without `.git`, and cannot enter the audit surface.

## 4. Transport layer

The server loop no longer knows about stdio. `mcp/server.rs` only deals with two traits, implemented in
`mcp/transport.rs` (attached under `server` via `#[path]`):

| Name | Responsibility | Constraint |
| --- | --- | --- |
| `FrameSource` | Yields one frame at a time: `Eof` / `Data(String)` / `TooLarge` | No `Send`: the read loop runs only on the caller's thread, so `!Send` types like `StdinLock` can be used directly |
| `FrameSink` | Receives one frame of bytes at a time, framing determined by the implementation | No `Send`; the concurrent entry point adds `Send + 'static` at the call site |
| `StdioSource` / `StdioSink` | One line per frame, flush after writing | Reads are capped at 32 MiB in the `fill_buf` layer, dropping as it reads when over the limit |

The signatures of `serve` / `serve_concurrent` are unchanged (`BufRead` + `Write`), wrapping a stdio implementation internally;
the truly transport-agnostic entries are `serve_frames` / `serve_frames_concurrent`. `server_tests.rs`
runs each with in-memory `MemorySource` / `MemorySink`, proving a full round can be served without touching file descriptors.

HTTP takes another path: request-response has no "frame by frame" stream; `mcp/http.rs` directly reads the whole
body, calls `Mcp::dispatch`, and returns one JSON response, not going through `FrameSource` / `FrameSink`. The two transports
share `Mcp` and the tool surface, not the loop.

## 5. HTTP transport (Streamable HTTP)

`mcp --listen 127.0.0.1:8765` mounts the same tool surface on `POST /mcp`. Sessions follow MCP's
Streamable HTTP: the `initialize` response header carries `Mcp-Session-Id`, and every later request must send it back;
`DELETE /mcp` ends the session; `GET /mcp` returns 405 — the server has no server-initiated push and does not open SSE long connections.
Each request and response is a single JSON-RPC message (arrays and batches are also accepted, and answered with arrays).

| Item | Convention |
| --- | --- |
| Endpoint | Only `/mcp`; all other paths 404 |
| Session | `initialize` issues `Mcp-Session-Id`; missing header 400 (`-32600`), invalid or deleted 404 (`-32001`) |
| Notifications | Messages without `id` return 202 with no body |
| Protocol header | When `MCP-Protocol-Version` is present it must be 2024-11-05 / 2025-06-18, otherwise 400 |
| Limits | Request headers 64 KiB (431), request body 32 MiB (413); only `Content-Length` accepted, chunked returns 411 |
| Listen | Loopback addresses only; when `Origin` is present it must be a local origin (anti DNS rebinding), otherwise 403 |
| Sessions | Cap of 64, beyond which 503; not reclaimed except by `DELETE` |

Client config follows the printed form: `trit-wspace mcp --print-config --listen 127.0.0.1:8765` gives
`{"mcpServers":{"trit-wspace":{"url":"http://127.0.0.1:8765/mcp"}}}`.

`mcp/http_tests.rs` starts a real listener and verifies over TCP: session issuance and validation, notification 202, invalidation after DELETE,
GET 405, cross-origin 403, oversized body 413, chunked 411, non-JSON 415, loopback-only binding.

## 6. Boundaries

- Real third-party clients (actual Claude Desktop / Cursor processes) were not tested; what is verified here is the same
  wire format; client-specific handshake differences still require a human to connect once.
- HTTP is request-response only: no server-initiated push (`GET /mcp` 405), and no authentication — it is positioned as
  local single-user; exposing it externally requires adding a reverse proxy, TLS, and access control yourself.
- The smoke test does not cover all argument combinations of the 22 tools, only the four main paths of read, write, error surface, and stats.