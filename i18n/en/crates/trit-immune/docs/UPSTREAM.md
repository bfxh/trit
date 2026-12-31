# Upstream Inclusion Rules (bfxh/trit)

> **One-sentence positioning**: trit-immune = **adjudication ledger kernel + ergonomics toolset**.
> The kernel is for the trit ecosystem (upstream inclusion); the toolset is for this tool's users (does not travel upstream).
> You (the maintainer) do not need to judge manually each time — `cargo build --no-default-features`
> one command yields the upstream-inclusion form; compiling = clean boundary.

## I. Three Inclusion Classes (Machine-Checkable)

Upstream form = module list left by `--no-default-features` build (pinned by feature gates):

| Layer | Modules | Inclusion stance |
|---|---|---|
| **Kernel (must include)** | trit / delta / journal / hlc / snapshot / migrate (ledger); dag / verdict / sandbox / propagate / policy / cull (adjudication); sync / transport (sync); bitparallel / auth / kani_proofs (compute verification); lifecycle / scheduler / design / vocab (production line); scan / diag / json / net (adjudication sources and guards); supply / vex / attest (supply chain and export) | ✅ Included with PR |
| **Tool layer (not included)** | recovery / import (git bridge) / template / server + FleetServer / daemon / lsp / taskmd / intake / fleet (including attack_chains, coords_fleet coordinate method surface) / coords (dependency coordinates; `CoordKey` / `derive_edges` / `attach_pins` are pure functions, can sink into kernel when really included) / harvest / adoption / `trit` CLI | ❌ Tool-specific |
| **Exceptions** | `tls` (already an optional feature), `compat` (PR branch only, trit-core interop — **goes to kernel when merged upstream**) | By context |

Rule in one sentence: **include whatever multiple tools share; exclude whatever is this tool's ergonomics**.
Test mnemonic: delete it, is the kernel still complete? Complete → tool layer; incomplete → kernel layer.

**Kernel layer grouped by subsystem** (included in default build, only this layer remains under `--no-default-features`):
ledger (delta/journal/hlc/snapshot/migrate) + adjudication (trit/dag/verdict/sandbox/
propagate/policy/cull) + sync (sync/transport) + compute and verification (bitparallel/auth/
kani_proofs) + production line (lifecycle/scheduler/design/vocab) + adjudication sources and export
(scan/diag/json/net/supply/vex/attest). **Tool layer enabled by default** (`full` feature).

## II. Selection Philosophy: Cost-Effectiveness Neutral, Radix Is a Parameter Not a Faith

The trit ecosystem does not do ternary fundamentalism:

- **Use whichever radix works**: 3-trit (K3 verdict), 5-trit (pack 1.6 bit/trit),
  4-trit (2 bit/trit = dual rail), even binary bit-planes — all are **parameters**.
  `TriWord` (dual rail, fast bit-parallel) and `TriPack` (5/byte, 20% smaller) coexist
  as an instance of this philosophy: fast vs compact, chosen by cost-effectiveness, not faith.
- **Binary too**: HLC stamps are binary mixed-radix (physical ms + counter + writer),
  K3 AND is "bad news dominates" — we keep it because **semantics mesh exactly** (falsification dominates,
  unknown freezes, deterministic convergence), not because "three is good".
- Test question when contributing tech upstream: **"Does this design still hold if switched to binary/quaternary?"
  Holds and is cheaper → use another radix, don't force three for three's sake; does not hold (ternary semantics necessary) → this is
  ternary's real territory".
- **Cost-effectiveness must look to the future, not only the present**:
  cost-effectiveness = current benefit + future evolvability − future migration cost.
  - 20% cheaper now but locks data into a closed format → future migration cost eats all benefit → choose carefully;
  - slightly more expensive now but aligned with ecosystem (e.g. TriPack isomorphically interoperable with upstream trit-codec::pack)
    → more worthwhile once future benefit is counted;
  - extra test question: **"How much to replace it in three years?"** Designs whose answer is "almost free"
    (reversible, coexistable, exportable) always take priority.

## III. Inclusion Process (Automated into Two Commands)

1. **Local dual-form verification**:
   ```text
   cargo test                     # full form: all 234 (default; measured in standalone repo 2026-11-01)
   cargo test --no-default-features   # kernel form: 154 (what upstream will receive)
   ```
   Kernel form compiles = zero reverse dependency between tool layer and kernel (currently decoupled: json_escape in
   json.rs, export_dag_tsv in journal.rs, adoption in tool layer).
2. **One-click sync** (`scripts/sync-upstream.sh`):
   ```text
   scripts/sync-upstream.sh <trit-immune repo> <trit upstream clone> [branch]
   ```

## III.5 Sync Process Discipline (Don't Let Agents Hang on Long Underlying Tasks)

Sync destructively rebuilds the upstream workspace (read-tree empties prefix) — four disciplines,
all pinned in the script:

1. **Patches as files**: the true source of upstream-specific content (compat, trit-core dependency) is
   `upstream/patches/*.patch` (git managed), workspace always rebuildable —
   nothing read-tree clears is unique;
2. **Idempotent**: each patch first `-R --check` (skip if already applied), script rerun after interruption **recovers**,
   no "half-synced" dead state;
3. **Layered verification**: `cargo check` (seconds) built into the script runs first; `cargo test`
   (minutes) **does not run automatically** — don't let agent tasks hang on long underlying tasks, humans decide when to run long verification;
4. **Outward actions confirmed by humans**: the script only does local sync, commit/push printed as suggestions for humans
   to execute — push is outward-facing, not automated.

## IV. Checklist for New Contributors

- [ ] Which layer does the new module fall in? (mnemonic: delete it, is the kernel still complete?)
- [ ] Does kernel form compile? (`cargo test --no-default-features`)
- [ ] Are new dependencies zero-dependency? (kernel must not introduce third-party crates)
- [ ] Cost-effectiveness check passed? (still holds if radix changed? if so choose the cheaper one)
- [ ] Is the test "any input is right" (property) or "this input is right" (example)?
      Kernel modules need at least one property test.