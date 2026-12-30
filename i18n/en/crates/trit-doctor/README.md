# trit-doctor: doctor's main entry point (seven faces + Belnap four-valued)

`publish = false`. Replicates the seven observation faces of `tools/doctor.py` and outputs the same `--json` schema; the state layer uses
`trit-belnap::B4` and does not touch hashing or JSON encoding.

> Status: **the main entry has switched to `trit-doctor`**. `tools/doctor.py` remains as a reference oracle and fallback when no Rust
> binary is available; it is not deleted or rewritten; the two implementations are independent, and A/B remains a regression test.

## Seven faces

| face | evidence | what it reads |
|---|---|---|
| `selftest` | `.agent/last-selftest.json` | Selftest summary; missing/bad JSON → UNAVAILABLE |
| `ledger` | `docs/ERRORS.md` + `tools/selftest.ps1` + registry | Fixed-column assertion numbers, ghost numbers, reverse drift |
| `registry` | `.agent/checks/registry.json` | Command/scope existence, without executing checks |
| `backlog` | `docs/ERRORS.md` | Section D + debt/to-do/unfixed keywords |
| `git` | `git status` / `for-each-ref` | dirty, branch, unpushed; not a repo → UNAVAILABLE |
| `gates` | `scripts/privacy_scan.py`, `scripts/docs_hygiene.py` | Exit codes only; reuses `.agent/doctor-cache.json` |
| `simchain` | `.agent/last-simchain.json` | Violation count; missing/bad JSON/self-contradictory → UNAVAILABLE |

## State lattice

| doctor | Belnap | Meaning |
|---|---|---|
| `OK` | `T` | Evidence present and true |
| `WARN` | `B` | Both green/red evidence present (debt/unfixed) |
| `FAIL` | `F` | Evidence present and false |
| `UNAVAILABLE` | `N` | Evidence absent; cannot judge true or false |

Aggregation uses `B4::and`: the weakest evidence decides the whole, not an average. `FAIL` does not change the exit code—faces are not gates.

## Run

```bash
# 主入口：安装一次后直接跑
cargo install --path crates/trit-doctor --locked
trit-doctor --root . --json

# 不安装
cargo test -p trit-doctor
cargo build --release -p trit-doctor
# 路径以 cargo metadata 的 target_directory 为准
<target>/release/trit-doctor --root . --json
pwsh tools/doctor_ab.ps1 -Runs 7      # 同机 A/B：暖态 < 0.15 s + JSON 逐字节
```

Same-machine readings (n=7, warm): Python 0.673 s / Rust 0.110 s (6.1×); cold `--refresh` (n=3):
1.393 s / 1.109 s (1.26×). In the real repo, warm/warm and cold/cold JSON are byte-for-byte identical except the top-level `at`.

## Boundaries

- Error text for bad JSON is not aligned word-for-word: serde and Python `JSONDecodeError` differ in wording; the state is still UNAVAILABLE.
- `git` / gates caching needs `git` on PATH (`cache_allowed` uses `git check-ignore` to decide whether it can write to disk).
- Warm state depends on two caches: `.agent/doctor-cache.json` (shared with Python) and
  `.agent/trit-doctor-git-cache.json` (this crate only, already in `.gitignore`).
- No stable peak-memory reading; release binary is about 4.4 MiB.
- Does not read cross-machine state, does not promise tamper resistance; `--refresh` only forces gates to rerun.

## Modules

`status.rs` (four-valued lattice and aggregation), `face.rs` (Face/Report), `time.rs` (UTC), `ledger.rs`, `registry.rs`,
`gates.rs` (fingerprints and gate cache), `git.rs` (git face and warm cache), `selftest.rs`, `simchain.rs`, `lib.rs` (seven-face orchestration),
`main.rs` (CLI and JSON/text output).