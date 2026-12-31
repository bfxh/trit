# trit-gamescan

Phase 0 core for game environment scanning, controlled fault injection, and recovery. Depends only on `trit-core`, no game engine or MCP SDK.

## Modules

- `Ternary` three-valued decision: reuses `trit-core`'s Kleene semantics; `True` pass, `False` fail, `Unknown` insufficient evidence.
- `WorldSnapshot`: canonical entity/resource/collider snapshot with stable hash.
- Structural rules: duplicate IDs, dangling parent, hierarchy cycles, non-finite Transform, zero scale, non-normalized quaternion, duplicate resource keys.
- `PenetrationOracle`: sphere / capsule / box pairwise collider penetration detection (incl. OBB SAT, capsule-box ternary search for closest point).
- `Mutation` / `MutationPlan` / `Mutator`: controlled state corruption.
- `RecoveryCoordinator`: checkpoint → inject → scan → rollback → verify; on failure degrade to pristine, then fail to quarantine.
- `ReplayWorld`: Phase 0 replay adapter; later Bevy/Unity/Unreal/Godot adapters go in separate crates.

## Verification

```bash
cargo fmt -p trit-gamescan -- --check
cargo clippy -p trit-gamescan --all-targets -- -D warnings
cargo test -p trit-gamescan
python scripts/module_budget.py
```

Current tests: 2 snapshot unit tests + 9 penetration integration tests + 15 Phase 0 integration tests, 26 total.

## Boundaries

- Currently no MCP server / agent airlock / real engine adapter.
- Penetration is collider-level analytic detection; mesh/visual bounds, CCD/swept, general convex GJK/EPA not implemented.
- Non-uniformly scaled sphere/capsule returns `Unknown`, never fakes `Pass`.

Design notes in [`docs/research/GAME-SCAN.md`](../../docs/research/GAME-SCAN.md).