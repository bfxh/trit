# trit-lsp: ternary language server (M0)

LSP for `.tri` (TTIR-0, single-expression three-valued logic). Editors just associate `.tri` with this binary.

**No second grammar/semantics.** Parsing goes through `trit_core::Parser`, truth tables through `trit_eval::eval`,
and every spelling in the operator table has a test guaranteeing the parser accepts it (`operators_round_trip`).
When the language changes, the LSP follows automatically; there is no "editor says error, `trit build` says fine".

## Capabilities (M0)

| Capability | Notes |
|---|---|
| Diagnostics | Same rules as the `trit build` frontend: a file may contain only one expression; parse error line/col maps directly to an LSP range |
| Hover | Operators: name, precedence, associativity, 3×3 truth table under the current three-valued semantics (computed live); variables/constants: explanation |
| Completion | Operators (including Unicode spellings), constant words, **variables in this file** |
| Document symbols | Variables in the file (`DocumentSymbol` kind 13) |

Three-valued semantics are chosen by `initialize`'s `initializationOptions.algebra`, accepting
`kleene`/`k3`, `lukasiewicz`/`l3`/`luk`, `bochvar`/`b3`; default `kleene`.

## Running

```bash
cargo build -p trit-lsp
# 二进制：target/debug/trit-lsp（stdio，LSP 帧）
```

Neovim (built-in LSP client):

```lua
vim.lsp.start({
  name = "trit-lsp",
  cmd = { "/path/to/trit/target/debug/trit-lsp" },
  root_dir = vim.fn.getcwd(),
  init_options = { algebra = "kleene" },
})
```

VS Code and others need a generic LSP client (e.g. a minimal shell around `vscode-languageclient`);
this repo does not ship editor plugins; the protocol standard is enough to connect.

## Design trade-offs

- **Full sync** (`textDocumentSync = 1`): `.tri` is a single-expression file; incremental sync complexity is not worth it.
- **Positions use UTF-16 code units** (LSP spec); Chinese comments do not throw off column numbers.
- **Only `.tri`**: not pretending to be a general language server, and does not parse a Verilog subset (that is `trit-build`'s M1 path).
- **M0 does not do**: rename/goto/references (variables are file-local anyway), formatting (needs a separate printer and easily diverges from semantics).

## Verification

```bash
cargo test -p trit-lsp                              # 26 个单测
cargo test -p trit-lsp --test wire                  # 真机：起子进程走完整 LSP 会话
cargo clippy -p trit-lsp --all-targets -- -D warnings
```

`tests/wire.rs` talks to a real process with `Content-Length` frames: initialize → didOpen (clean file) →
hover (cell-by-cell assertions on the Bochvar truth table) → completion → documentSymbol → didChange (bad input yields diagnostics) →
shutdown/exit. Protocol regression relies on this, not mocks.

## Known limitations

- The only supported `.tri` grammar is defined by the `trit-core` parser; multi-line expressions are currently unsupported (consistent with `trit build`).
- Diagnostics are syntax-level only; `trit build`'s exhaustive recheck/e-graph rewriting does not run in the LSP (too expensive, and belongs to the build).
- No `workspace/didChangeWatchedFiles`: files changed outside the editor require reopening or a save trigger.