# Component map: frontend / backend / semantic layer / cross-cutting tools

> To look up the toolchain, maturity and gaps by Python ecosystem capability, see [GPU-MODEL-TOOLCHAIN-MAP.md](GPU-MODEL-TOOLCHAIN-MAP.md) first.

> How the scanning system uses this map:
> - **Artifact surface** (`trit-redteam binary`): the `side` field decides artifact ownership —
>   `.wasm` / HTML = **frontend artifact**, PE / ELF = **backend (native) artifact**;
>   leak/path checks run on both artifact kinds (an API key embedded in frontend bytecode is a real threat).
> - **Network surface** (`trit-procscan run` → `network_roles`): within the sampling window,
>   **listening = acting as backend**, **initiating connections = on the current side**, both = dual role;
>   this is a behavioral role, not the process's permanent identity.
> - **Source surface** (`scripts/hazard_gate.py`): the allowlist only covers **execution backend kernels**
>   (the source of the cap is there) — raw-pointer-like matches in frontend/semantic-layer crates are red by default.

## Layered map (28 crates + playground)

### Browser frontend

| Component | Evidence | Notes |
|---|---|---|
| `playground/` | Pure HTML/JS, no build; `data-wasm` / `data-mode` / `data-seq` explicit state | Web UI: evaluation/truth table/equivalence, Belnap equivalence, netlist ATPG |
| `playground/verify/` | Zero npm dependencies, Node 22 + CDP; 111 preset differential cases + 600 fixed-seed fuzz cases + 2767 checks/round + random interaction/LTL + AX accessibility tree + tab arrow keys/Home/End and pure-keyboard end-to-end workflows + slow-load gate/interaction gating before ready/JS glue and WASM 404 error states + 6-viewport responsive layout + WCAG 1.4.12 text spacing and plain-text rendering of untrusted content + IME composition input and Ctrl+Enter race + A4 print media readability and PDF output + forced-colors mode system-color readability and non-color cues + field-level error semantics and AX error-description association + tab re-selection idempotence and clearing stale output on switch + result naming live region and AX context association + WCAG contrast/rendered-pixel visual audit + 59 mutation gates/2 oracle-tamper controls + multi-browser matrix | Real-browser end-to-end verifier, see `docs/engineering/FRONTEND-VERIFICATION.md` |
| `trit-wasm` | `api.rs` / `api_belnap.rs` pure Rust implementation + `exports.rs` wasm-bindgen thin wrapper; `examples/frontend_oracle.rs` reuses the same API | WASM bindings for playground (compile target `wasm32`) |

### Language frontend (turn text into structure)

| Component | Evidence | Notes |
|---|---|---|
| `trit-core` (Parser/AST part) | `ast.rs` + `parser` module | `.tri` text → expression tree; `Ternary`/bit-parallel is the kernel shared by frontend and backend |
| `trit-lsp` | LSP JSON-RPC / stdio subprocess | Editor service: diagnostics (incl. deep ternary lint), hover truth tables, navigation |

### Compiler backend (turn structure into artifacts)

| Component | Evidence | Notes |
|---|---|---|
| `trit-build` | Produces `truth.tritbin` / `lookup.c` / `direct.c` / `design.v` | Simplification + exact re-check + multiple targets |
| `trit-circuit` | Verilog export module | Netlist level: X propagation, ATPG, tech mapping |

### Execution backend (runtime kernels for data/artifacts)

| Component | Evidence | Notes |
|---|---|---|
| `trit-ops` | Raw pointers + AVX kernels (hazard gate allowlist) | CPU streaming kernels: mask/lookup, 15.8× f32 |
| `trit-dot` | POPCNT bit-parallel (hazard gate allowlist) | XNOR+POPC dot products and block sparsity |
| `trit-gpu` | WGSL kernels (`--features gpu`) | GPU ternary matrix multiplication; new device identity and multivalue kernels see [GPU-DEVICE-ID-MULTIVALUE.md](GPU-DEVICE-ID-MULTIVALUE.md) |
| `trit-codec` / `trit-texture` / `trit-float` | Pure libraries | Encoding / asset container (GF(3) CRC) / ternary floats |

### Semantic layer (truth semantics shared by frontend and backend)

`trit-eval` (evaluation/truth tables/equivalence), `trit-sat` (SAT decision), `trit-bdd` (canonical form),
`trit-mdd` (multi-valued decision diagrams + GF(3)/GF(2^k) multi-modulus residues + certificates),
`trit-policy` (decision tables), `trit-schedule` (three-state scheduling), `trit-belnap` (four-valued opt-in).

### Experimental layer (training and models, producing ternary weights)

`trit-learn` (quantization/STE/component base), `trit-train` (QAT linear layers), `trit-net` (ternary networks + TRN1),
`trit-attn` (trainable attention blocks), `trit-graph` (three-state graph/TriMPNN), `trit-machines` (SNN/cellular/hierarchical circuits).

### Cross-cutting security tools (for digging at ourselves)

`trit-unsafe` (K3 unsafe audit), `trit-redteam` (artifact red team: hardening/leaks/dual-rail/fuzz/side channels),
`trit-procscan` (dynamic behavior scan + network roles/tracing), `scripts/hazard_gate.py` (concurrency/memory high-risk gate).

### Entry points and umbrella crates

`trit-cli` (`trit` command line), `sansheng` (unified re-export).

## Boundaries (don't guess)

- `trit-core` is both the language frontend (parser) and the shared frontend/backend kernel — assign layers by module, not the whole crate;
- "frontend" in this repo means the **browser surface** (playground/WASM), not desktop GUI;
- Artifact-side recognition only looks at magic numbers/text signatures (`\0asm`, `<!DOCTYPE html`, PE/ELF headers);
  renamed/disguised artifacts are out of scope (that's `attrib` attribution's job).