# trit-procscan

Process behavior scanning + automatic analysis + MCP config checkup.

## Boundaries (first say what can't be collected)

Local measurements run **not as admin**; kernel ETW process/file/image providers don't start. So v1 only collects:

| Collectable | Not collectable (report says "not collected", no guessing) |
|---|---|
| Process tree, command line, CPU, working set | Who read which file |
| Modules loaded per process (DLL paths) | Registry access |
| TCP connections and remote addresses | DNS queries, UDP |
| Writes in specified directories (mtime/size diff) | Kernel driver/syscall-level events |
| Lines the target itself writes to stdout/stderr | Memory contents, behavior beyond command line |

## Three subcommands

```bash
# 1) 起一个命令，记录它和子进程干了什么；顺便落 JSONL 供离线复算
trit-procscan run --watch ./out --events events.jsonl -- some.exe --flag

# 2) 对已有事件流重放分析
trit-procscan analyze events.jsonl

# 3) MCP 配置体检：逐个 server 做一次 stdio 握手
trit-procscan mcp ~/.qoder/mcp.json --timeout-ms 8000
```

Each subcommand supports `--strict`: exits 1 on medium/high findings (usable as a CI gate).

## Analysis rules (state evidence only)

`spawns-shell`, `spawns-network-tool`, `encoded-command-line`, `loads-module-from-temp`,
`writes-executable`, `outbound-connection` (loopback and intranet not reported), `many-processes`.

The report gives process/module/connection/disk-write counts, top five CPU, and evidence lines for each finding.
**Draws no "it's moving laterally" conclusion** — that needs file reads, registry, etc. this tool can't get.

## MCP checkup: measuring context cost

- Startup time: spawn → `initialize` response (incl. interpreter/package-manager cold start)
- Tool count, **schema bytes** of `tools/list` (≈ tokens = bytes/4)
- Top 5 largest tools (by schema size)
- Suggestions: `npx-launch` (slow, network-dependent), `slow-startup` (>2s), `schema-heavy` (>20 KB),
  `no-tools`, `duplicate-tool-names`, duplicate tool names across servers

Measured (local `~/.qoder/mcp.json`, 2026-10-25):

| server | Startup | Tools | schema | ≈ tokens |
|---|---|---|---|---|
| `rea` | 1682 ms | **207** | **3,158,358 B** | **~790k** |

Single tools eating 45k tokens each: `compare_web_captures` (181 KB), `inspect_analysis_view` (170 KB).

## Not done

- Non-admin lacks the ETW global view; attributing file reads/writes needs admin + ETW/WPR.
- MCP checkup only does stdio; remote (`url`) servers skipped.
- Doesn't analyze or attack the Rust runtime (future separate project).