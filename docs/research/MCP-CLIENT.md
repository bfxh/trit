# MCP 接入：客户端配置与真实进程冒烟

日期：2026-12-13
范围：`crates/trit-wspace/src/cli/cli_mcp.rs`、`scripts/mcp_smoke.py`、`.github/workflows/ci.yml` 的
`mcp smoke (stdio client)`。

## 为什么还要这一层

`tests/mcp_contract.rs` 直接调 `Mcp::dispatch`，测的是**服务对象**。客户端实际踩的坑都在
**进程边界**上：stdout 混进一行日志就让整个会话解不动；`initialize` 之后不发
`notifications/initialized` 有的客户端会被拒；并发模式下响应乱序，`id` 配错就串话。
这些只能在真子进程上验。

## 1. 客户端配置

`trit-wspace mcp --print-config` 直接打印可粘贴的配置块：`command` 取当前可执行文件的
绝对路径，`--root` 规范成绝对路径（`--root .` 不会原样留在配置里），Windows 的
`\\?\` verbatim 前缀会被去掉。宽根（`/`、盘符根、家目录）在这里就拒绝——打印一份
指向家目录的配置，等于把「启动时拒绝」推迟到用户粘完才报错。

```
trit-wspace mcp --print-config --root /path/to/repo
```

输出（`serde_json` pretty，键按字典序；`config_shape_is_stable` 钉住键名与 `args` 顺序）：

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

Claude Desktop 放 `claude_desktop_config.json` 的 `mcpServers` 下，Cursor 放
`.cursor/mcp.json`，其余客户端只要认 `mcpServers` 这个形状就能用。

`--root` 决定 `path` 参数能读到哪：工具面把 `--root` 当边界，越界返回 `path_denied`。
**不要**把 `--root` 指到 `/` 或用户主目录——服务启动时会 `refuse_wide_default_root`
直接拒绝，理由与白名单规则见 `docs/research/MCP-HARDENING.md`。

环境变量不需要写进配置；要调就设 `TRIT_MCP_CONCURRENCY` /
`TRIT_MCP_CACHE_BYTES` / `TRIT_MCP_MAX_INLINE_BYTES`，优先级低于命令行参数。

## 2. 冒烟脚本

```
cargo build -p trit-wspace            # 或 --release
python scripts/mcp_smoke.py           # 自动找 target/{release,debug}/trit-wspace[.exe]
python scripts/mcp_smoke.py --bin /path/to/trit-wspace --timeout 60
```

脚本自带一个 2-2-1 网络夹具（Python 里按 `codec.rs` 的 WSP1 语法拼出来，FNV-1a 64
校验和现算），所以不依赖仓内任何二进制夹具文件。它跑十项：

| # | 检查 | 期望 |
| --- | --- | --- |
| 1 | `initialize` | 回协议版本、`serverInfo.name == "trit-wspace"`，`instructions` 含 `artifact_ref` 与 `expect_state` |
| 2 | `notifications/initialized` | 不回包（下一条响应仍属于下一次请求） |
| 3 | `tools/list` | 22 个工具，每个 `additionalProperties: false`、`annotations.openWorldHint` 是布尔 |
| 4 | `wsp_read` | 回 `w:` 前缀的 `artifact_ref` 与 16 位 `state` |
| 5 | `wsp_patch verify=strict` 无 oracle | `isError: true` + `missing_oracle` |
| 6 | `wsp_patch` 传旧 `expect_state` | `isError: true` + `state_mismatch` |
| 7 | `wsp_patch` 传正确 `expect_state` | `verification.ok: true`、`level: structural`，且 `state` 变了 |
| 8 | `wsp_stats` | `metrics.requests` 累计、`tools == 22` |
| 9 | `--concurrency 4` 下 8 条 `tools/list` | 100–107 全部各回一次，无重复、无缺失 |
| 10 | 全程 stdout | 每一行都是 `jsonrpc: "2.0"` 的 JSON，没有日志污染 |

本机（Windows，`target/debug`）实测输出：

```
initialize: 2025-06-18
tools/list: 22 个工具，annotations 齐全
read / strict / expect_state / patch / stats: 通过
concurrency 4 × 8 请求: id 全部配对
mcp smoke: ok
```

行为验证（带 oracle 的 exact / loss）不在这一层：脚本不重实现三值前向，避免和 Rust
实现各写一份、对不上时不知道信谁。那条路由 `tests/mcp_contract.rs` 的
`verification_reports_exact_with_oracle` 守住，冒烟这里只钉「缺 oracle 会被拦」的错误面。

## 3. CI

`ci.yml` 的 `mcp smoke (stdio client)` 作业：`cargo build -p trit-wspace --locked` 之后跑
同一份脚本。它只跑 ubuntu、不跑三 OS 矩阵——冒烟验的是协议面，跨平台差异由
`fmt + clippy + test` 的矩阵覆盖。

`scripts/self_update.py` 的 `GATE_EXEMPT` 登记了 `mcp_smoke.py`：它要一个编好的二进制才
有读数，零参数在无 `.git` 的隔离副本里跑不起来，进不了审面。

## 4. 传输层

服务循环已经不认 stdio 了。`mcp/server.rs` 只跟两个 trait 打交道，实现在
`mcp/transport.rs`（用 `#[path]` 挂在 `server` 下面）：

| 名字 | 职责 | 约束 |
| --- | --- | --- |
| `FrameSource` | 一次给一帧：`Eof` / `Data(String)` / `TooLarge` | 无 `Send`：读循环只在调用方线程跑，`StdinLock` 这种 `!Send` 能直接用 |
| `FrameSink` | 一次收一帧字节，分帧方式由实现定 | 无 `Send`；并发入口在调用点补 `Send + 'static` |
| `StdioSource` / `StdioSink` | 一行一帧，写后 flush | 读在 `fill_buf` 层限 32 MiB，超限边读边丢 |

`serve` / `serve_concurrent` 的签名没变（`BufRead` + `Write`），内部包一层 stdio 实现；
真正与传输无关的入口是 `serve_frames` / `serve_frames_concurrent`。`server_tests.rs`
用内存里的 `MemorySource` / `MemorySink` 各跑一遍，证明不碰文件描述符也能服完一轮。

HTTP 走的是另一条路：请求-应答没有「一帧一帧」的流，`mcp/http.rs` 直接读整段
body、调 `Mcp::dispatch`、回一条 JSON，不走 `FrameSource` / `FrameSink`。两条传输
共用的是 `Mcp` 与工具面，不是循环。

## 5. HTTP 传输（Streamable HTTP）

`mcp --listen 127.0.0.1:8765` 把同一套工具面挂到 `POST /mcp` 上。会话按 MCP 的
Streamable HTTP：`initialize` 的响应头带 `Mcp-Session-Id`，之后每个请求都要带回；
`DELETE /mcp` 结束会话；`GET /mcp` 回 405——服务端没有主动推送，不开 SSE 长连接。
请求与响应各是一条 JSON-RPC（也接受数组批次，回数组）。

| 项 | 约定 |
| --- | --- |
| 端点 | 只有 `/mcp`，其余路径 404 |
| 会话 | `initialize` 发 `Mcp-Session-Id`；缺头 400（`-32600`），无效或已删 404（`-32001`） |
| 通知 | 没有 `id` 的消息回 202、无 body |
| 协议头 | 带 `MCP-Protocol-Version` 时必须是 2024-11-05 / 2025-06-18，否则 400 |
| 上限 | 请求头 64 KiB（431）、请求体 32 MiB（413）；只收 `Content-Length`，chunked 回 411 |
| 监听 | 只允许回环地址；带 `Origin` 时必须是本机来源（防 DNS rebinding），否则 403 |
| 会话数 | 64 个上限，超了 503；`DELETE` 之外不回收 |

客户端配置照打印：`trit-wspace mcp --print-config --listen 127.0.0.1:8765` 给出
`{"mcpServers":{"trit-wspace":{"url":"http://127.0.0.1:8765/mcp"}}}`。

`mcp/http_tests.rs` 真起监听、走 TCP 验：会话签发与校验、通知 202、DELETE 后
失效、GET 405、异源 403、超长体 413、chunked 411、非 JSON 415、只绑回环。

## 6. 边界

- 没有测真实第三方客户端（Claude Desktop / Cursor 的实际进程）；这里验的是同一种
  线格式，客户端特有的握手差异仍要靠人接一次。
- HTTP 只做请求-应答：没有服务端主动推送（`GET /mcp` 405），也没有鉴权——定位是
  本机单用户；对外暴露要自己加反向代理、TLS 与访问控制。
- 冒烟不覆盖 22 个工具的全部参数组合，只覆盖读、写、错误面、统计四条主路径。
