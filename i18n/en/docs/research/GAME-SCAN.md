# GAME-SCAN: game environment scanning, fault injection, and recovery (Phase 0)

## Scope

`crates/trit-gamescan` is an engine-agnostic game environment scanning core:

- Scan structural/physical invariants of a running world;
- Do controlled state pollution in an isolated test instance;
- Every pollution is a rollbackable transaction: checkpoint → inject → scan → rollback → verify;
- On recovery failure, degrade to pristine checkpoint; if that fails, quarantine—never continue sick;
- Express pass/fail/unknown via `trit-core::Ternary`; `Unknown` never masquerades as `Pass`.

Currently **does not include**: MCP server, agent airlock, Bevy/Unity/Unreal/Godot adapter, mesh-level clipping, CCD/swept, general convex GJK/EPA. Engine and protocol dependencies belong to adapter crates, not this crate.

## Modules

| Module | Contents |
|---|---|
| `snapshot` | `WorldSnapshot`, entity/resource/collider snapshots, stable hash, canonical ordering |
| `findings` | `Ternary` conclusions, `Finding`, `RuleOutcome`, `ScanReport` |
| `rules` | Structural rules: duplicate IDs, dangling parents, hierarchy cycles, non-finite Transform, zero scale, non-normalized quaternion, duplicate resource keys |
| `penetration` | `PenetrationOracle`: pairwise sphere/capsule/box penetration, OBB SAT, capsule-box ternary search for nearest points |
| `chaos` | `Mutation`, `MutationPlan`, `Mutator` |
| `recovery` | `CheckpointStore`, recovery verification, checkpoint → pristine → quarantine |
| `replay` | Phase 0 replay adapter |

## Three-valued verdicts

Scan conclusions directly reuse `trit-core::Ternary` (Kleene semantics):

- `True` = pass;
- `False` = fail;
- `Unknown` = insufficient evidence / missing capability / geometry not covered.

Aggregation uses `&` (Kleene conjunction): any `False` is fail; otherwise any `Unknown` is unknown; only all `True` passes.
This mapping avoids treating "not measured" as "no problem", and is semantics later MCP/agent output must preserve.

## Penetration oracle

Supports:

- sphere-sphere;
- sphere-capsule;
- capsule-capsule;
- sphere-box (OBB);
- capsule-box (slab intersection + ternary search nearest point);
- box-box (15-axis OBB SAT, including rotation);
- triggers skipped by default, bidirectional layer/mask match, disabled skipped;
- outputs depth/normal/contact points, graded Medium/High/Critical by depth;
- invalid collider or non-uniformly scaled sphere/capsule returns `Unknown`, does not fabricate results.

Not implemented: mesh/visual bounds penetration, CCD/swept high-speed tunneling, general convex GJK/EPA.

## Fault injection and recovery

```text
baseline scan
  -> checkpoint + verify
  -> apply mutations (receipts)
  -> scan polluted state
  -> always rollback
  -> verify recovery (hash / counts / tick / collider count / rule parity)
  -> resume or quarantine
```

- By default all injections abort; commit only when explicitly promoted to a persistent test fixture.
- Checkpoint recovery fails → pristine fallback.
- Recovery verification fails or post-recovery rule signature differs from baseline → keep degrading.
- All fail → `Quarantined`; the caller must destroy/restart the instance, must not resume.
- Recovery itself must be chaos-tested: restore failure, verify injection failure, apply mid-way failure.

## Relation to the OpenAI FUSF paper

Reference:

> OpenAI. *The free uniform spanning forest is a factor of IID.* 2026-09-25. (external preprint;
> link not stored in repo, search by title.)

Only three design principles are cited:

1. Separation of observation and rules: adapters provide snapshots, core rules judge, agents don't conclude directly from raw observation;
2. Rootless / relabeling equivariance: rules do not depend on a privileged entity, camera, or iteration order;
3. Borel factors are not finitary local algorithms: the scanner must declare its own scope/timeout/sampling range, and return `Unknown` when evidence is insufficient.

That paper studies the free uniform spanning forest (FUSF), not a game scanner; this crate is not a sampling implementation of FUSF, nor does it claim the paper proves this design.

## Verification

```bash
cargo fmt -p trit-gamescan -- --check
cargo clippy -p trit-gamescan --all-targets -- -D warnings
cargo test -p trit-gamescan
python scripts/module_budget.py
```

Phase 0 tests: 2 snapshot unit tests + 9 penetration integration tests + 15 Phase 0 integration tests, 26 total.