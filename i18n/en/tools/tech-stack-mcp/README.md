# trit-tech-stack-mcp

Exposes bfxh/trit's ternary tech-stack policy as an MCP tool: **new Python is only allowed in tests**.

## Build

```bash
cargo build --release
```

## MCP config

```json
{
  "mcpServers": {
    "tech-stack": {
      "command": "<abs>/tools/tech-stack-mcp/target/release/trit-tech-stack-mcp"
    }
  }
}
```

Transport is stdio (one JSON-RPC 2.0 message per line).

## Tools

- `validate_path {path}` → `{"path": "...", "allowed": true|false, "rule": "...", "reason": "..."}`
- `policy {}` → full rule text (test-only extensions, test paths, legacy exemptions, applicability, exceptions)

## Rules

- New/overwritten `.py` may only land in `tests/`, `test/`, `spec/`, `test_*.py`, `*_test.py`, `conftest.py`;
- Legacy exemptions, no retroactive cleanup of existing `.py`;
- Other languages (Rust / TS / Go / …) unrestricted;
- Exceptions only from the task brief's `explicit_override`.

See `docs/tech-stack-policy.md` at the repo root for full details.