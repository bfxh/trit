# Tech-stack policy: new Python is only allowed in tests

Status: default rule (2026-11-28), applies to all bfxh/trit ternary projects and all agents.

## 1. Rules

- **New or overwritten** `.py` may only land in test locations:
  - Directories: `tests/`, `test/`, `spec/` (incl. subdirectories)
  - Filenames: `test_*.py`, `*_test.py`, `conftest.py`
- `.py` writes in production paths (`src/`, `tools/`, repo root, etc.) are **rejected outright** — a hard constraint, not a score deduction.
- **Legacy exemption**: no retroactive cleanup of existing `.py` (`tools/*.py` and other old scripts stay untouched).
- Other languages (Rust / TS / Go / …) are not restricted, still follow the project's existing stack.
- Sole exception: explicit authorization in the task brief (`explicit_override`), one-shot and written into the brief.

## 2. Enforcement

| Scenario | Mechanism |
| --- | --- |
| Write tools inside `trit-agent-kernel` | `write_file` calls `tech_stack::validate_write_path` before writing |
| Other projects / external agents | MCP: `validate_path` tool of `tools/tech-stack-mcp` |
| Subagents / external CLI subagents | Overreach in receipt's `stack.added` / `stack.used` judged by `validate_stack` |
| Bulk checkup / audit | Call MCP `policy` for rules, then `validate_path` per path |

MCP usage:

```bash
cd tools/tech-stack-mcp && cargo build --release
# MCP 配置示例
# {"mcpServers": {"tech-stack": {"command": "<abs>/tools/tech-stack-mcp/target/release/trit-tech-stack-mcp"}}}
```

Tools:

- `validate_path {path}` → `{"path": "...", "allowed": true|false, "rule": "...", "reason": "..."}`
- `policy {}` → full rule text (test-only extensions, test paths, legacy exemptions, applicability, exceptions)

## 3. Boundaries (honest)

- Only blocks "writes via tools/MCP"; `bash` redirection, external CLI subagents modifying disk directly are out of scope,
  need extra shell-write detection or post-hoc audit.
- Only constrains new/overwritten files, doesn't scan existing.
- Rules are path and extension level, don't parse file contents (don't judge whether `.py` is test or production code).