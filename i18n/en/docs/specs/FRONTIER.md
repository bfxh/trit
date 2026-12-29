# Frontier Design Charter

> In one sentence: the main library and programming model use only **frontier practice**; old designs are not carried forward by default unless one can give a criterion showing they **still hold today**.
> User wording (2026-11-28): what is wanted is "frontier, new things, comprehensively stronger than them"; many old designs are unusable from every angle,
> no need to keep carrying them — not "copying the mainstream counts as correct".

## 1. Five Hard Constraints

### 1.1 Default MCP and Default Tools

The main library and programming model **default** to these two chains, rather than each project writing its own:

- Policy enforcement surface: [tech-stack-mcp](../../tools/tech-stack-mcp/README.md) (MCP tools `validate_path` / `policy`);
- Acceptance orchestration surface: `tools/agent_verify.py` (any gate refusal refuses the whole thing).

New "default components" are registered in `DEFAULT-TOOLS.json` (same directory), with a clear statement of what they replace and why they are stronger.

### 1.2 Against Old Designs

Every design change writes three things at once:

1. **What the old practice was** (specific to structure/interface, not "it used to be messy");
2. **Why not carry it forward** (observable reason: performance, error surface, concurrency, decidability);
3. **Criterion for the new practice** (command + reading or property assertion).

A change without this comparison is treated as "continuing the old design" and does not enter main. Criteria land in review and `CHANGELOG.md` entries.

### 1.3 No God Objects (Both Upstream and Downstream)

- Source files ≤800 lines (`scripts/module_budget.py` defaults to a full ratchet, covering `.rs/.py/.lean/.sh/.ps1/...`; existing debt files over 800 are frozen at their current value, only decreasing);
- Per-type responsibility surface ratchet (Rust): pub field count of `pub struct/enum`, pub fn count of `impl` (multiple impl blocks for the same type are **summed**, counted after lexical cleanup), ledger `scripts/god_object_surface.json`; **new types register ≤16 on first entry** (current entries and distribution are read directly from the ledger JSON, no hardcoded statistics that go stale in prose), existing entries frozen at their current values, only decreasing; criterion `cargo test -p trit-policy --test god_object_surface`;
- Non-Rust responsibility surface ratchet: Python/Lean/PowerShell/JS/Shell/Go/WGSL/C count the smallest machine-checkable responsibility surface per language (module public declarations/function count; public methods of Python/JS classes; fields of Lean structures, inductive constructors), ledger `scripts/god_object_surface_nonrust.json`, comments/strings undergo lexical cleanup first; limits for new files/new types are in script `scripts/god_object_surface_nonrust.py` (no hardcoded stale statistics), existing frozen, only decreasing;
- **Downstream dependents are equally covered**: being "just a consumer" does not allow giant structures or implicit global state.

### 1.4 Outperformance Without Quality Regression

Any "stronger / faster / cheaper" gives all three things; missing one does not count:

| Element | Requirement |
|---|---|
| Baseline | The implementation and version being compared (official implementation, second implementation, or naive oracle) |
| Readings | Reproducible command + numbers (throughput, memory, concurrency scaling, latency quantiles) |
| Negative results | Which dimensions **do not** beat it and why, written into docs rather than deleted |

Degradation over 10% in any of performance, concurrency, or memory counts as not achieved; "outperformance without quality regression" takes priority over "more features".

### 1.5 Mathematical Verification and Numerical Templates

- Numerical paths default to the established template standards (quantization / STE standards unified in `crates/trit-train`), not one per author;
- Key properties have cross-checking by Verus, Lean, or an independent oracle; "self-consistency" is not accepted (see the four S-level thresholds and S+ additions in [AGENT-TASK-STANDARD](../AGENT-TASK-STANDARD.md) §2);
- Parts that cannot be formalized (floating-point kernels, external formats) are explicitly written as "differential evidence", not stated as theorems.

## 2. Gate Mapping (Machine-Checkable)

| Constraint | Criterion | Command |
|---|---|---|
| Default tool registration | Manifest fields complete + paths exist | `cargo test -p trit-policy --test frontier_design` |
| God object | Source line-count ratchet | `python3 scripts/module_budget.py` |
| God object (responsibility surface) | Type pub item ratchet (Rust; lexical cleanup + impl sum) | `cargo test -p trit-policy --test god_object_surface` |
| God object (non-Rust responsibility surface) | Module public surface + type/struct responsibility surface ratchet (all non-Rust source in repo) | `python3 scripts/god_object_surface_nonrust.py` |
| Capability claims backed | Reproducible pointer or reading | `python3 scripts/claims_evidence.py` |
| S/S+ thresholds | Task package fields complete | `cargo test -p trit-policy --test frontier_design` |
| Mathematical verification | Verus/Lean report | `python3 scripts/verify.py` |

## 3. Boundaries (Honest)

- Gates check "is it registered / is there a reading", not "is the design truly more frontier"; the latter relies on review and negative results.
- Existing debt is not retroactive: new rules constrain only additions and touch points (same rule as language policy).
- Tool rewrites (such as prettier-like formatters) are dispatched as S-level task packages, see [FRONTIER-FORMATTER-TASK.md](FRONTIER-FORMATTER-TASK.md); after rewriting, test first, then replace the default component.

## 4. Related Documents

- S-level thresholds: [AGENT-TASK-STANDARD.md](../AGENT-TASK-STANDARD.md)
- Tech stack (Python only for test code): [tech-stack-policy.md](../tech-stack-policy.md)
- Where new code goes: [LAYERS.md](../positioning/LAYERS.md)
- Status terminology (which words are allowed): [STATUS.md](../positioning/STATUS.md)