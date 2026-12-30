# Rust Toolchain Update Policy

> Goal: **prioritize security updates, but do not pin old stable forever**. A full rebuild is the normal cost of switching compiler versions, not a failure.
> This document covers only the toolchain; for build cache and target size see [BUILD-PERF.md](BUILD-PERF.md).

## 1. Hard Rules

1. **Follow stable**. CI, release, and daily development all use rolling stable; `rust-version = "1.101"` is the compatibility floor,
   moving with the latest stable since 2026-12-27 (repos depending on trit align together); a slow local build does not pin an old version long-term.
2. **Security updates first**. When there is a security advisory or point release, update and re-verify within 24–48 hours; regular six-week releases go to the maintenance window.
3. **The same gate set for every update**:
   - `cargo build --workspace --locked`
   - `cargo clippy --workspace --all-targets --locked -- -D warnings`
   - `cargo test --workspace --locked`
   - `python scripts/module_budget.py`
   - Documentation changes additionally run `python scripts/docs_hygiene.py` / `python scripts/doc_pointers.py`
4. **Record versions**. CI prints `rustc --version` and `cargo --version` before compiling; release artifacts/logs carry
   `rustc -vV`, avoiding unattributable failures later.
5. **Accept the first full rebuild**. When the rustc version changes, target fingerprints all invalidate; this is cache correctness, not a broken cache config.
   Sharing target across versions or expecting sccache to reuse artifacts across compiler versions does not work. CI's `rust-cache` rolls
   with the rustc version: first round cold, later rounds warm.
6. **Fix forward, do not pin long-term**. Prefer fixing new stable lint/compile failures forward. Only when a compiler regression is confirmed,
   temporarily pin `rust-toolchain.toml` to the previous stable, while opening an issue and writing a regression deadline;
   restore stable immediately after the fix.
7. **Toolchain updates are not dependency security**. Keep weekly `cargo audit` and `security gate (quick)`; audit/fuzz tooling
   installs from prebuilt binaries, not a full source build.

## 2. 2026-12-27 Status

- 2026-12-27 user policy: this repo and repos depending on trit upgrade together to the latest Rust stable at that time; MSRV no longer pinned at 1.89.
- This repo: `workspace.package.rust-version` raised from 1.89 to **1.101**, `crates/trit-immune/Cargo.toml` synchronized;
  CI job renamed `MSRV (1.101)` (pin `dtolnay/rust-toolchain@4c1076c`, the 1.101 branch),
  `.github/required-checks.txt` and the required check names in branch protection switched to `MSRV (1.101)`.
- Local machine: rustup 1.29.4; default `stable-x86_64-pc-windows-gnu` = **1.101.0** (`rustc 1.101.0 (4fe83d837 2026-12-22)`);
  MSVC stable = 1.101.0; nightly (gnu / msvc) = 1.103.0-nightly. elan 4.5.0, Lean default v4.37.1 (latest stable release).
- 1.101.0 verification readings:
  - `cargo clippy --workspace --all-targets --locked -- -D warnings`: 154.6s, rc=0
  - `cargo test --workspace --locked`: 5440 passed / 0 failed / 16 ignored, 564 `test result:` lines, 717s, rc=0
    (clean main shallow clone, `-j 4`; two other sessions' Lean processes occupied memory on the same machine, without `-j` it once OOM-interrupted, not a code failure)
- cargo 1.101 manifest lint newly reports unused-dependency warnings (several at workspace level + `trit-ops`'s `trit-log`,
  the latter used only in the `bench-tools` bench binary); warnings only, rc unaffected.
- Exception (pinned upstream, not this repo's choice): `verus.yml`'s `toolchain: "1.100.0"` and `scripts/verify.py`'s
  `host_toolchain()` are bound by Verus `0.2026.11.22.1ce6a59` (its `rust-toolchain.toml` is 1.100.0).
  Raise again when Verus releases a new version; until then, `verify.py`'s **bridge** and **proptest** `cargo test` invocations on its toolchain
  carry `--ignore-rust-version` (they are not MSRV gates; MSRV is guarded by the `MSRV (1.101)` job).
- Kani: `0.68.0`'s compiler is 1.100.0-nightly, below 1.101, cargo refuses to build trit-core; upgraded to `0.69.0`
  (beta-2026-12-22, the first Rust 1.102 beta, satisfying >= 1.101 and still an upstream-pinned version).
- By the way: the `agent-checks` job and `trit-thread-sweep.yml` explicitly install current stable — the ubuntu-latest image's preinstalled
  Rust is still 1.100.1 (image lags stable), so Rust tests that really compile in the registry would be blocked by MSRV.
- New clippy 1.101 lint: `manual_isolate_lowest_one` (`trit-circuit/src/sat/coverage.rs` switched to
  `u64::isolate_lowest_one()`, stable since 1.101).

### 2026-11-30 Status (Historical)

- Local default GNU stable was **1.99.0** (`rustc 1.99.0` / `cargo 1.99.0`); it had once been upgraded to 1.100.1 then rolled back per
  the current development policy; 1.100.1 remains installed on the machine but is not default.
- MSVC stable still 1.99.0; nightly unchanged.
- 1.100.1 verification readings (before rollback):
  - `cargo build --workspace --locked`: 30.8s, rc=0
  - `cargo clippy --workspace --all-targets --locked -- -D warnings`: 22.4s, rc=0
  - `cargo test --workspace --locked`: 3983 passed / 0 failed / 2 ignored, 483 suites, 556.1s
- 1.100.1 first round exposed 13 unused-dependency warnings (7 workspace-level, 6 crate-level),
  rc unaffected; this round's build hygiene cleaned them and re-verified under 1.100.1.
- CI stable jobs now print `rustc --version` / `cargo --version` before compiling;
  `quality.yml`'s `cargo-audit` / `cargo-fuzz` switched to prebuilt installs, no longer compiling from source weekly.
- Known boundary: CI's `sccache-action` still only installs the binary, has not taken over rustc; current gains mainly come from
  `rust-cache` and nextest. Wiring sccache is another matter; do not count its historical gains in the build ledger yet.

## 3. Reproduce

```bash
# toolchain
rustc -vV
cargo --version
rustup show active-toolchain

# post-update gates (Windows full tests need PowerShell directory in PATH)
cargo build --workspace --locked
cargo clippy --workspace --all-targets --locked -- -D warnings
cargo test --workspace --locked
python scripts/module_budget.py
```

## 4. Rollback

- Temporary pin writes only `channel = "stable"`, not a specific point version; write the previous stable only when a regression is confirmed,
  with an issue and recovery deadline.
- Local rollback command: `rustup default <上一个 stable>`; old toolchains are kept for reproduction.
- When freezing/unfreezing the toolchain, check whether CI's `rust-cache` key rolls with the version, so old target is not treated as a new-version artifact.