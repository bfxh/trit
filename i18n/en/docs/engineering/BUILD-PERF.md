# Build Performance: Measurements, Trade-offs, and Landings (2026-11-10)

> Scope: every reading here is **actually run** on this machine or in CI, with the command given next to the reading; paper/blog numbers cite their source and are marked "not reproduced".
> This document answers one question: **how low can compile time still go, and at which layer does squeezing pay off.**

## 0. One-line conclusion

Marginal compiling on this machine is already "root-code level" (changing one crate → `cargo check` **3.1s**, test binary **5.4s**;
from zero `cargo check --workspace` **10.9s**, 24 cores / NVMe). The real waste is not local, it is in CI:
**a scripts-only PR still fully recompiles the Rust code** (10 of the 12 minutes in the Windows job are spent on unchanged Rust).
What landed here is pulling such changes out of the cargo matrix; sccache was added locally, but its benefit has clear boundaries (see §3);
test execution switched to cargo-nextest (cross-binary parallelism, see §8). CI's main compile cache is still `rust-cache`'s target
directory cache; sccache only truly hooked `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED` onto rustc on 2026-12-16
(evidence and correction for the earlier never-effective state are in §8; post-wiring readings are in the §8 addendum).
> Toolchain version switches are not part of this document's "performance regression" scope: when the rustc version changes, target fingerprints all invalidate, and the first full rebuild
> is expected behaviour. For the update cadence, re-verification gate, and temporary pinning boundaries see [RUST-UPDATES.md](RUST-UPDATES.md).

## 1. Local readings (24-core Intel Ultra 7 270K Plus, NVMe SSD, rustc 1.99.0)

| Scenario | Command | Reading |
|---|---|---|
| From-zero whole-workspace check (201 compile units) | `CARGO_INCREMENTAL=0 cargo check --workspace --locked` (empty target) | **10.9s** wall / 108.5s total CPU |
| Incremental check after changing one crate | after editing `trit-core`, `cargo check -p trit-core` | **3.1s** |
| Test binary after changing one crate | same as above then `cargo test -p trit-core --lib --no-run` | **5.4s** |
| From-zero whole-workspace build (with codegen + link) | `CARGO_INCREMENTAL=0 cargo build --workspace --locked` (empty target) | **29.9s** |
| Clean rebuild on the same path + warm sccache | same as above (same target path, `cargo clean` first) | **21.3s (113 hits, -29%)** |
| Different target directory + sccache | same as above (different target dir) | **30s, 0 hits** |

Workspace scale: **37 crates, 292 locked dependency packages**. The 201 units of `cargo check --workspace`
squeezed into 11 seconds on 24 cores shows the frontend (parse/typecheck/borrow) is no longer the bottleneck;
further squeezing has marginal returns in **linking and duplicate compilation**, not in "making rustc faster".

## 2. Where compile time goes: by layer

1. **Do not recompile** (cache): compiling the same code a second time = 0. CI already uses `Swatinem/rust-cache`; local uses sccache (§3).
2. **Compile less** (scope): compile only the reverse-dependency closure of changed crates (`scripts/ci_scope.py` already does this).
   **The gap filled this time**: when the change set touches no Rust surface at all, not even the closure is computed — the cargo matrix is skipped outright (§4).
3. **Compile faster** (parallelism/linking): 24 cores + dev's default `codegen-units=256` already maxes out frontend parallelism;
   Linux defaults to `rust-lld` since Rust 1.90, so linking needs no extra configuration.
4. **Test faster** (execution): cargo-nextest cross-binary parallelism (see §8).

## 3. sccache: capability boundaries matter more than the switch

This machine has sccache 0.19.0 installed, with user-level config: `rustc-wrapper = "sccache"`, cache directory on SSD,
`SCCACHE_BASEDIRS` normalising source roots. Measured boundaries:

- **Same target path**: after clearing, rebuild 29.9s → **21.3s** (113 hits). Effective for "delete target / change feature and rebuild".
- **Different target path (different worktree)**: **0 hits**. `--out-dir` enters the cache key,
  `SCCACHE_BASEDIRS` only normalises source paths and cannot rescue a different target directory name ⇒ **25 worktrees do not share**.
  Sharing a target directory can make hits happen, but brings cargo lock contention and mutual fingerprint invalidation, so not recommended.
- Conclusion: **sccache's benefit is concentrated in "path-stable" scenarios** (same-worktree rebuild, deleting target and rebuilding);
  fast switching across many worktrees relies on incremental compilation (already on by default) + 24-core parallelism, not caching.
  CI apparently "uses the same path every time"; since 2026-12-16 ci.yml has wired the rustc wrapper and GHA backend (see §8 addendum),
  and the earlier attribution correction that only the binary was installed without wiring rustc is likewise kept in §8.
- **2026-11-29 local re-measurement**: `sccache --show-stats` total hit rate **55.83%** (Rust **53.69%**, C/C++ 100%),
  cache **3.0 GiB / 10 GiB limit**; non-cache reasons include `incremental` 360 times, `crate-type (bin)` 96 times.
  Conclusion: daily `dev` should keep incremental compilation, not turn it off to chase sccache hit rate; only non-incremental scenarios like `lean`/CI are better suited to sccache.
- **Same-day basedirs completion**: previously `SCCACHE_BASEDIRS` listed only the target root; now added the main worktree and 8
  `trit-*` / `wt/verify-point-ops` source roots, avoiding different source absolute paths producing different cross-worktree keys.
  After restarting sccache, re-measured one `lean` build: of 38 requests, `multiple input files` 16, `incremental` 15,
  `crate-type (bin)` 4, still all uncacheable. Conclusion: basedirs only solves path normalisation, cannot turn uncacheable requests into cacheable ones;
  hit rate is still dominated by incremental and bin, so stop claiming extending basedirs brings benefit.

Disabling method: delete the two `[build] rustc-wrapper` lines in the user-level cargo config, or override once with
`RUSTC_WRAPPER=`; no other side effects.

## 4. CI measurement breakdown and this change

Taking PR #238's (scripts only + mutation registry) Windows job as an example, the 12-minute total broken down by step:

| step | duration | notes |
|---|---|---|
| Test | 240s | full `cargo test --workspace` |
| Test (trit-gpu gpu feature, shader smoke) | **372s** | compile wgpu/`gpu` feature + 1×1×1 smoke |
| Clippy | 41s | full `--all-targets` |
| rust-cache restore | 19s | restoring still costs after a cache hit |
| fmt / others | < 10s | |

For the same commit, ubuntu 3m40s, macOS 4m15s — **about 10 of Windows' 12 minutes are unnecessary**:
the PR touched no Rust file. Landed change (`.github/workflows/ci.yml`):

- The "Detect docs-only" step is extended to **"change set contains no Rust surface"** (output key keeps `only_docs`):
  when everything is in `docs/`, `*.md`, `scripts/`, `.github/`, `sweeps/`, `tests/` (fixtures only), `other-languages/`,
  `benchmarks/`, `t3/`, skip fmt/clippy/test and their feature variants.
- Safety justification: the main workspace only contains `crates/*`; `other-languages/`, `benchmarks/` are not members;
  `t3/` is an independent workspace (run by `t3.yml` itself); Rust tests read no files under `scripts/`
  (`trit-orch`'s cross-check tests read JSON fixtures inside the repo).
- Gate-family jobs (module budget / mutation / test surface / hazard / secret etc.) are not in this job and run as usual.
- Expected: scripts-class PR Windows job 12min → **about 1 minute** (only checkout, Rust install, cache, and fmt decision remain).

## 5. Not adopted and why (all tried or investigated, not unconsidered)

| Technique | Conclusion | Reason |
|---|---|---|
| Trim dev debug info (this repo `line-tables-only`, dependencies `false`) | **Landed** (§10) | On 11-11 only the GPU-smoke step was measured: `CARGO_PROFILE_DEV_DEBUG=0` **27.2s vs 27.5s**, that step's bottleneck is wgpu compilation; on 11-15 re-measured over the whole test build: 75% of test-binary bytes were debug info, size halved, build about 35% faster |
| nightly `-Zthreads` / `-Zshare-generics` | Watching | External measurement about 22.7% ([Depot](https://depot.dev/blog/guide-to-faster-rust-builds-in-ci), not reproduced); requires nightly, conflicting with this repo's stable/MSRV policy |
| Cranelift backend (dev builds) | Not adopted | Still requires nightly components; external reports fail directly on low-level dependencies (same source) |
| mold (Linux linker) | Not needed | Linux defaults to `rust-lld` since Rust 1.90 ([Rust official blog](https://blog.rust-lang.org/2025/09/01/rust-lld-on-1.90.0-stable/)), switching again has marginal benefit |
| cargo-nextest (test execution) | **Landed** (readings in §8) | Cross-binary parallelism; local warm state 63.7s → 58.4s (2502 tests, 24 cores) |
| sccache in CI (GHA backend) | **Wired on 2026-12-16** (previously only the binary was installed, see §8) | Previously workflows set neither `RUSTC_WRAPPER` nor `SCCACHE_GHA_ENABLED`, so sccache did not take over rustc; now both are written to `GITHUB_ENV`, see `sccache --show-stats` on a real run for effect. CI benefit is still mainly `rust-cache` + nextest (§8) |
| Sharing target directories across worktrees | Not recommended | Lock contention + mutual fingerprint invalidation; measured 0 cross-directory sccache hits, shared dirs are hard to get both |

## 6. Reproduction commands

```bash
# 本机全工作区冷检查（换一个空 target 目录，去掉本机配置里的 target-dir 影响）
CARGO_INCREMENTAL=0 CARGO_TARGET_DIR=<空目录> cargo check --workspace --locked

# 边际循环
#  （改动任意 crate 后）
cargo check -p <crate>            # 期望 ~3s 级
cargo test -p <crate> --lib --no-run

# sccache 读数
sccache --show-stats | grep -E "Cache hits|misses"

# CI 各 step 耗时（把 <run-id> 换成任意一次 CI 运行）
gh api repos/bfxh/trit/actions/runs/<run-id>/jobs --jq '.jobs[] | {name, started_at, completed_at}'
```

## 7. Rollback

- The CI scope change only affects the `if:` condition; rollback = restore that regex line.
- Local sccache: delete the two `[build]` lines in the user-level cargo config; the cache directory can be deleted directly (rebuildable).

## 8. Test execution: cargo-nextest (landed 2026-11-11)

- **Local (24 cores, warm state, 2502 tests / 1 skipped)**: `cargo test --workspace --locked` **63.7s**,
  `cargo nextest run --workspace --locked` **58.4s** (execution 50.0s) — plenty of cores locally, so only ~8% benefit;
  on CI's 4-core runners cross-binary scheduling benefits more (see below).
- **CI first round (cache miss, whole-repo cold compile)**: Windows job 727s → 700s, macOS 255s → 217s, Ubuntu 220s → 200s;
  among them the `Test` step 240s → 218s (plus a separate doctest step 7s; nextest does not run doctests, doctests are listed separately).
- **CI steady state (`rust-cache` hit, same commit rerun)**: Windows job **727s → 493s (-32%)**, among them GPU smoke 372s → 219s, Test 240s → 167s; macOS 255s → 222s, Ubuntu 220s → 200s.
  Note: the target cache only becomes warm on the second pass (first pass fully compiles); this pass's benefit comes from restoring `rust-cache` + nextest cross-binary parallelism.
- Cost: install steps sccache 1s (installed but not wired to rustc, see below), nextest 3s (`taiki-e/install-action`, version pinned).
- Policy: `cargo nextest run $SCOPE_ARGS --locked` and `cargo test $SCOPE_ARGS --locked --doc` appear as a pair;
  missing either counts as test-surface shrinkage.

**Attribution correction (2026-11-15)**: the two places above (first round/steady state), together with this section's original title, previously said "sccache cold cache /
sccache hit" — wrong. sccache in CI never took effect; `rust-cache` is the only compile cache. Evidence:

- Both `git log -S "RUSTC_WRAPPER" -- .github/workflows/ci.yml` and
  `git log -S "SCCACHE_GHA_ENABLED" -- .github/workflows/ci.yml` are empty: these two variables never entered this file.
  `git log -S "sccache-action" -- .github/workflows/ci.yml` has only one entry: `05131a58` (#404).
- The ci.yml on the #404 branch (`git show 0a8d2743:.github/workflows/ci.yml`) has only a single `sccache-action` install
  step, and nowhere sets sccache as the rustc wrapper; `sccache-action` installs the binary and exports `SCCACHE_PATH`,
  but does not take over cargo invocations.
- The latest main CI (run 43591149930, Windows job 591s) log: `Compile requests 0`, `Cache hits 0`,
  `Cache location Local disk` (runner local disk, not the GHA backend); that job's `rust-cache` was
  `full match: true`. The same phenomenon repeated on all four jobs of #502 (§10).
- So 727s → 493s should be credited to "`rust-cache` hit + nextest", not sccache. This pair of numbers comes from #404's
  run at the time; the branch was deleted after merge and only the last CI run remains (that change set was `.github/` only, skipped entirely by `only_docs`,
  compiling nothing), so it can no longer be reproduced from CI — this document treats it as "reading at the time, mechanism deducible, not reproduced again"; the reproducible alternative reading
  is §10's fourth round.
- Truly wiring sccache is another matter: the workflow needs `RUSTC_WRAPPER` and `SCCACHE_GHA_ENABLED: true`, plus another round of
  measurement. This PR does not wire it, nor claims its past "benefit".

**Wiring addendum (2026-12-16)**: `.github/workflows/ci.yml` now wires it — after installing
`mozilla-actions/sccache-action` (version pinned `v0.19.0`), `RUSTC_WRAPPER=sccache` and
`SCCACHE_GHA_ENABLED=true` are written to `$GITHUB_ENV`; `CARGO_INCREMENTAL=0` is already in the job env, satisfying sccache's
cache condition. The earlier `Compile requests 0` conclusion only described the pre-wiring state and no longer represents the current workflow.
Whether it works cannot be judged only from a `rust-cache` full match run (with no compile requests sccache naturally shows 0):
look at `--show-stats` (`Compile requests` / `Cache hits` / `Cache misses`
and job wall time) from a cold-cache or cache-generation-change round. PR #1511's first-round Windows job (`e52241a5`) changed the `rust-cache` key but artifacts in old cache were still valid for the new
profile, so the whole round had zero `Compiling`, and `--show-stats` was still `Compile requests 0`, so that round likewise does not count as
a real measurement. If the hit rate gives no positive wall-clock benefit, delete the install and wiring steps back, and do not leave "looks cached" noise.

**Measured wrap-up (2026-12-17)**: after wiring, spot-checked 2026-12-16 CI runs (such as `49931339922`, `49931102915`);
at the end of each job `Post sccache（GHA 后端）` automatically prints `--show-stats`:

| Platform | Sampled job result | Conclusion |
|---|---|---|
| Ubuntu | Of 1788 compile requests, 1703 uncacheable (909 multiple input files, 668 crate-type, 109 bin, etc.); the 85 cacheable all hit (another run had 36 hit / 7 miss, with 7 writes after misses); read hits take about 20–57 s, no read/write errors | sccache truly takes over rustc, cached hits are valid |
| macOS | Of 1745 requests, 1600 uncacheable; the 145 cacheable all hit (another run had 43 hit / 16 miss + 16 writes); no read/write errors | Same as above |
| Windows | Later steps' env lacked `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED`, `Compile requests 0`, cache location `Local disk` | Wiring failed: that step's default shell is pwsh, `$GITHUB_ENV` is undefined, variables were not written |

So keep sccache and the wiring, and explicitly add `shell: bash` to the "接入 sccache" step to fix Windows;
`rust-cache` remains the main force (1700+/1745 requests are clippy / bin / multiple input files and other forms sccache does not cache),
the two are complementary rather than substitutes.

Windows measurement validation after the fix (run `49939341091`, temporarily triggered on a branch with Rust changes): after `接入 sccache`, the step env contains both `RUSTC_WRAPPER: sccache` and `SCCACHE_GHA_ENABLED: true`; `Post sccache`'s cache location changed to `ghac` (no longer `Local disk`); under cold cache `Compile requests 2263` / `executed 531` / `misses 526` / `hits 0`, `Cache errors 0`. Subsequent hit conditions need to be sampled and confirmed after the same build runs continuously on Windows.

**Warm-hit recheck (2026-12-17)**: after the fix, PR #1544 (run `49953288538`) Windows job `153970225816` re-ran the same build; the log has `RUSTC_WRAPPER: sccache`、`SCCACHE_GHA_ENABLED: true` all present; `Post sccache` readings: `Compile requests 2269` / `executed 531` / `Cache hits 469` (C/C++ 1, Rust 468) / `Cache misses 57` (all Rust) / `Cache hits rate 89.16%` / `Cache errors 0` / `Average cache read hit 0.066 s`, cache location `ghac`. Windows wiring truly works and warm-cache hit rate is high, so keep the sccache configuration.
But wall-clock benefit is not yet confirmed by a same-scope A/B: that job took 845s total, the post-fix control job (Windows job `153895392294` of run `49931339922`) was 800s; step durations Clippy 71s→97s, nextest 570s→542s, GPU check/test 4s→20s and 9s→34s. Runner load and change scope differ, total time is not obviously shorter, and hit rate cannot be directly converted to wall-clock benefit; to evaluate later, compare two rounds with sccache on/off for the same commit and same scope.


## 9. Worktree artifact placement: E: policy auto-propagation (landed 2026-11-14)

The leftover gap in §3: the local override file that points `target-dir` to the artifacts disk `cargo-target/...` was only placed manually in the main worktree
(`.git/info/exclude` is not committed), so every worktree created by `git worktree add` lacked it — build artifacts were
written back to the D drive until it filled up (actually happened on 2026-11-14: D drive 100%, linking reported `No space left on device`).

Two layers landed this time:

- **Local auto layer**: `.git/hooks/trit-hooks.py` (post-checkout, an uncommitted local asset) idempotently generates `.cargo/config.toml` on
  checkout/worktree add; conditions: the policy root (the artifacts disk's
  `cargo-target/` directory) exists + top level has `Cargo.toml` + config does not yet exist. Generation failures are silent; the hook never blocks checkout.
- **Committed layer**: `scripts/wt_target.py`(`--all` / `--status` / `--status --sizes` / `--orphans` / `--prune-orphans` / `--cache-report` / `--prune-caches` / `--self-test`) turns the same
  logic into a copyable, auditable batch tool; `--status --sizes` also shows each worktree's target size and orphan candidates,
  `--orphans` only reports `trit-*` targets with no same-name worktree and no same-name code checkout, and only `--prune-orphans` deletes explicitly;
  `--cache-report` reports `.trit-cache`, and only `--prune-caches` explicitly prunes;
  `.gitignore` includes `.cargo/config.toml`; `AGENTS.md` engineering policy gains a one-line pointer. New clones without the local hook use this to fill the gap.

Each worktree still has an independent target directory, not shared (§3: sharing = cargo lock contention + mutual fingerprint invalidation);
`SCCACHE_BASEDIRS` now includes the artifacts-disk policy root and 9 worktree source roots, so cross-directory rebuilds have sccache as a fallback; measurement is still limited by uncacheable requests (§3).

### 9.1 Optional in-memory target profile (landed 2026-12-16)

Off by default. Enabled only with explicit `TRIT_RAM_TARGET=1` + `TRIT_RAM_ROOT=<已挂载内存盘目录>`;
`scripts/wt_target.py` only recognises existing mount points, does not mount or install drivers. Checks in order before enabling: root directory exists and is writable,
available physical memory ≥ `TRIT_RAM_MIN_FREE_GB` (default 8) — if any fails, automatically falls back to `TRIT_RAM_FALLBACK_ROOT`
(default D drive `cargo-target` directory, write mode creates it on demand). `--status` prints `mode`/`reason`
(`ram` / `disk` / `disk-fallback:low-memory` etc.). Only `target/` goes to memory: source, `out/`, and
`.trit-cache` stay on disk; hot build artifacts are not compressed (decompression slows linking), cold-layer compression reuses `.trit-cache`'s gzip
and sccache's zstd. Existing generated config (containing `generated by scripts/wt_target.py`) is idempotently rewritten with the policy root,
manual config is not overwritten; multiple worktrees each use `<RAM_ROOT>/<树名>`, and parallel experiments multiply memory use, so off by default.
Self-test `python scripts/wt_target.py --self-test` covers off by default, memory threshold, fallback for missing root/not writable/cannot read memory,
and generated-config rewrite on root change (42 items).

**Manual preparation once memory is available (Windows, optional, does not auto-install drivers)**:

- Suggested 16 GiB+ available physical memory before enabling; `python scripts/repo_doctor.py --build` directly prints current available memory,
  threshold, `mode`/`reason`, target free space, and whether nextest/sccache are available.
- Manually create a RAM-only disk with ImDisk Toolkit / OSFMount and mount it at a fixed drive letter (start with 4–8 GiB, only for
  `target/`; cleared on reboot, does not wear the SSD, and conveniently keeps experiment branches from polluting each other). The script does not install drivers or mount disks.
- PowerShell enables it temporarily only in the current session (still off by default):
  `$env:TRIT_RAM_TARGET = "1"`、`$env:TRIT_RAM_ROOT = "<已挂载内存盘目录>"`, then run
  `python scripts/wt_target.py --status`; only `mode=ram reason=ok` means it took effect, otherwise it automatically falls back to disk according to `reason`
  (such as `disk-fallback:low-memory`).
- Only hot `target/` goes to memory: source, `out/`, and `.trit-cache` stay on disk; with multiple parallel experiments each worktree takes
  its own share of memory, calculate the total before enabling. `--status` keeps truthfully reporting disk fallback when memory is insufficient, and never forces writes to the RAM disk.

## 10. Build slimming: narrow the gap fill, parallel GPU smoke, debug-info reduction (landed 2026-11-15)

**Narrow the gap fill (`scripts/ci_scope.py`)**: `scripts/**` was previously in the "cannot map to a crate ⇒ full" list,
though it does not participate in Rust compilation (§4 already used this to skip whole scripts-only PRs). Sampled 40 merged PRs: 36 went full,
of which 32 only because they casually edited ledgers (baselines / registries) under `scripts/`. After skipping via `NEUTRAL_DIRS`,
the same sample's full builds 36 → **4**, 30 narrowed by crate, 6 skipped the Rust matrix entirely; the remaining 4
(`Cargo.lock`, `.gitignore`, workflow, closure 38/45) all deserve full. The precondition is enforced by code: `rust_reads`
scans each member's `*.rs` and `Cargo.toml`; if a reference to `scripts/` appears (comments excluded), that run kicks it
out of the neutral set, falls back to full, and names the file:line in the log. The MSRV job narrows with the same ruler (previously every PR
did a full build + test).

**Backgrounding GPU smoke (`.github/workflows/ci.yml`)**: the 1×1×1 smoke on Windows WARP is pure runtime
(sampled PR 263s, the longest segment of that job's 516s), and it does not depend on nextest/doctest/clippy. Changed to two steps:
after Clippy, compile on the spot with `--no-run` (compile errors fail red immediately), run the case in the background; at job end the "— wait" step prints the full
log and fails red by exit code (a missing background process fails red via a 20-minute timeout). fmt/clippy fast-fail is unaffected.
The PR introducing it (#502) ran three rounds in CI, all three whole-repo cold compiles (`rust-cache` restored invalidated
old cache before the generation change, see "debug-info reduction" below). Smoke on the critical path is only "— start" + "— wait": 97s / 50s / 137s
(previously serial 272–375s). Windows job 528s / 436s / 689s, main's last 6 post-merge full builds 583–751s (normal
about 600s); the same job varies by 250s across the three rounds, so under cold compilation the whole job's speed cannot be judged. ubuntu / MSRV / macOS likewise
(274/214/306s, 266/157/248s, 350/341/329s, main 177–222s, 164–251s, 185–310s).

**Fourth round (warm cache, run 43632123371, head `bd1dc0a4`, same commit)**: the first three rounds restored old keys from before the key change
(`v0-rust-check-Windows_NT-…`), full match but invalid artifacts, so all three were whole-repo cold compiles. The fourth round restored the
new key with the root `Cargo.toml` hash (`v0-rust-ed26d419…-check-Windows_NT-…`, `full match: true`), artifacts
valid; all four jobs' `rust-cache` were `full match: true`, sccache still `Compile requests 0`:

| job | Fourth round (warm cache) | main warm-cache baseline |
|---|---|---|
| fmt + clippy + test (windows-latest) | **446s** (19:35:43→19:43:09) | 583–751s (normal about 600s) |
| fmt + clippy + test (ubuntu-latest) | **157s** | 177–222s |
| fmt + clippy + test (macos-latest) | **190s** | 185–310s |
| MSRV (1.88) | **171s** | 164–251s |

(The table above is the fourth round's historical readings; the fifth round raised MSRV to 1.89 because `rusqlite 0.41` needs rustc 1.89;
from 2026-12-27 MSRV rises with stable to 1.101, and the current CI job name is `MSRV (1.101)`.)

On Windows, smoke on the critical path is only "— start" **14s** (19:37:09→19:37:23) and "— wait" **109s**
(19:41:12→19:43:01). Policy: same commit, `rust-cache` full match, and the fourth round outside the three cold-compile rounds — only
this round is comparable to main's warm-cache baseline; the first three rounds' job durations (528/436/689s) are not, for reasons above. Reproduction: `gh api
repos/bfxh/trit/actions/jobs/<job-id> --jq '.steps[] | {name, started_at, completed_at}'` gets step
start/end; whether full match is seen in that job's log rust-cache step's `Restored from cache key "…" full match:
true`.

Incidental fix: the full-fallback branch forgot to set `needs_build_gpu` (introduced in #376), so on push to main trit-build's
GPU tests and clippy were always skipped; now fixed (it only runs more).

**Debug-info reduction (root `Cargo.toml`)**: `[profile.dev] debug = "line-tables-only"`,
`[profile.dev.package."*"] debug = false`, test profile inherits dev. Panic backtraces still have repo file:line;
debug-assertions / overflow-checks / opt-level unchanged — what is tested and how it is judged is unchanged, only no longer generating full
debug info nobody reads. Local measurement (x86_64-pc-windows-gnu, debug info is DWARF embedded in binaries, same shape as Linux;
`cargo test -p trit-wspace --no-run --locked`, empty target dir, bypassing sccache, one round with order swapped):

| Metric | Before | After |
|---|---|---|
| target directory | 4362 MB | 2184 MB (−50%) |
| test binaries (58) total | 2227 MB | 1094 MB (−51%) |
| of which debug-info sections | 1675 MB (75%) | 579 MB (−65%) |
| wall time (two rounds) | 40.3s / 38.2s | 25.9s / 25.5s (about −35%) |

The 27.2s vs 27.5s in §5 measured the GPU-smoke step (bottleneck wgpu compilation); the test build links dozens of
test binaries, so debug-info generation, movement, and disk writes are the bulk. Linking in CI also gets lighter, and dependency artifacts `rust-cache` stores/fetches shrink too. To step-debug, temporarily set `debug` back to `true` locally (local temporary change, revert before commit).

Changing the profile also changes the CI cache generation: `rust-cache`'s key only hashes dependencies (`Cargo.lock` and the dependency sections of each manifest),
not `[profile]`. #502's first three CI rounds all full-match restored main's old cache (main's most recent push also used
the same key), all artifacts were invalid under the new profile and the whole repo recompiled, then it was not saved because "key already exists" — after merge main
would also stay like this. Now ci.yml / mutation.yml's `rust-cache` both carry `key: ${{ hashFiles('Cargo.toml') }}`,
so a change to the root manifest changes the generation (dependency changes already change the key via `Cargo.lock`). Also: sccache in CI never took effect —
each job log says `Compile requests 0`, cache location is local disk (not the GHA backend): `sccache-action` only installs the binary,
the workflow set no `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED`. Verification conclusion (checked one by one with `git log -S`):
`RUSTC_WRAPPER` and `SCCACHE_GHA_ENABLED` are both absent from `.github/workflows/ci.yml` history, the two variables
never entered this file; `sccache-action` was introduced only once in #404 (`05131a58`), and even then no wrapper was configured.
So crediting the benefit to sccache in §8 was wrong; see that section's "attribution correction". Wiring it is another matter:
from 2026-12-16 `ci.yml` wires `RUSTC_WRAPPER` / `SCCACHE_GHA_ENABLED`, current state and reading policy in §8 "wiring addendum".

**Relapse prevention (`scripts/worktree_guard.py` + `scripts/gitflow.py`)**: the reclaim rules were already in AGENTS.md,
yet 33 merged-PR worktrees accumulated — nobody runs it, and external targets are not deleted. Now `--apply` also deletes that tree's
`策略根/<树名>` external target (only deletes absolute-path, outside-tree, same-name ones no other worktree points to; the policy root
itself never matches the name and is never deleted); the current worktree is protected via `git rev-parse --show-toplevel`, the main worktree explicitly protected;
`gitflow.py worktree add` runs it automatically before creating (best effort, disable with `TRIT_NO_AUTO_RECLAIM=1`); self-test hooked into
CI's recovery job. The repo setting "automatically delete head branches after merge" is enabled.

**Rollback**: each item is an independent single place — empty `NEUTRAL_DIRS`, merge ci.yml's two steps back into one, remove the last two
profile sections from `Cargo.toml`, set `TRIT_NO_AUTO_RECLAIM=1`.

### 10.1 Optional SAT + minimal `clap` + `lean` build profile (landed 2026-11-29)

`trit-circuit` bundles ATPG/bridge/X-pessimism into the `sat` feature. Workspace dependencies turn it off by default, `trit-build` inherits directly; SAT consumers `sansheng`, `trit-cli`, `trit-wasm` explicitly enable `sat`. With SAT off, `trit-circuit`'s dependency tree **53 → 20** packages (including the root package). `trit-build`'s `clap` is further reduced to the minimal set `std / derive / help / usage / error-context / suggestions`, dropping the colour terminal chain, dependency tree **50 → 39** packages; neither `varisat` nor `anstream` enters the graph.

Root `Cargo.toml` gains `[profile.lean]` (inherits dev, `incremental = false`, `debug = false`). Single-package measurement for `trit-build` in a clean isolated target:

| Profile | target size | Notes |
|---|---|---|
| `dev` (no SAT + minimal clap) | 211.8 MiB | keeps incremental and repo line tables |
| `lean` (no SAT + minimal clap) | 114.9 MiB | no incremental, no repo debug |
| pre-change `dev` record | 327.8 MiB | same policy last round, reference only |

Usage: `cargo build --profile lean -p trit-build`. The whole-workspace main target is currently about 2.0 GiB (re-measured after cleaning old `trit-build` artifacts); the `lean` profile generates no incremental directory. Stale root `target` 963.7 MiB and orphan external-clone same-name target 31.2 GB were deleted, restoring that disk's free space from 0 to 78.2 GiB. Full explanation and test readings in `docs/reference/TERNARY-TOOLCHAIN.md` §14.1.

Orphan targets are now only reported by `python scripts/wt_target.py --orphans`, and deleted explicitly only by `--prune-orphans`; the criterion requires neither a same-name worktree nor a same-name code checkout (preventing accidentally deleting targets of external clones like the external clone). On 2026-11-29 that directory was measured to still correspond to an external clone and a process merging a PR, so it was left untouched.

Cache maintenance gains explicit entry points: `--no-cache` one-off build does not write `.trit-cache`; `--cache top --cache-top N` lists largest blobs by `stored` bytes; `--cache-prune-after` prunes after a successful build according to `--cache-keep`; `--cache-max-bytes M` further squeezes within budget by "newest manifest first + unique blob stored bytes". Default behaviour unchanged; effective only with explicit arguments.

`--verify-c` and `--verify-hdl` no longer enter the cache key: after hitting the same artifact, only the requested verification is run and `verified` written back to `build.json` / manifest. C cross-check writes `verified.c`; HDL rebuilds `design_tb.v` / `expected.mem` from `truth.tritbin`, runs iverilog, and writes `verified.hdl`. `--verify-hdl` and `--emit-verilog` share the `design.v` cache key, so tb/mem no longer split the artifact cache.

`wt_target.py` gains `.trit-cache` inspection: `--status --sizes --cache-report` reports directory, manifest count, and size; `--prune-caches --cache-keep N [--cache-max-bytes M]` explicitly invokes `trit-build --cache prune`, deleting nothing unless `--prune-caches` is explicit. Public CI does not persist `out/`, so CI does not run real prune; `.github/workflows/ci.yml` adds an unconditional `wt_target --self-test` gate covering prune argument assembly, one call per cache directory, and the missing-`trit-build` failure branch, so scripts-only changes can be caught too. Pipelines preserving artifacts across jobs can add `--cache-prune-after --cache-keep N` after the build command, or run `--cache prune` / `wt_target` inspection separately.

2026-11-29 test strengthening: `trit-build` grew from 191 to **227 passed / 1 ignored**, 36 new tests; among them 54 groups of random expressions cross-checked line by line against an independent `trit_eval` oracle on kleene/lukasiewicz/bochvar, plus cache multi-manifest/budget/corruption recovery, CLI contract, and `wt_target` 27/27 self-tests.

### 10.2 Optional `dist-min` size profile and duplicate-dependency audit (landed 2026-12-16)

`[profile.dist]` already has stripped symbols + thin LTO + single CGU; to squeeze size further use the separate profile
`[profile.dist-min]` (inherits dist, `panic = "abort"`), with default `dist` / `release` / `dev` all unchanged.
Local x86_64-pc-windows-gnu clean-target measurement of `cargo build --profile dist --locked -p trit-cli --bin trit`
`trit.exe`: **4,171,264 → 3,526,144 bytes (-15.5%)**, wall time 54.8s → 68.3s (must be selected explicitly; releases still default to `dist`).

The cost is changed panic semantics: panic does not unwind, `Drop` does not run, `catch_unwind` cannot catch; services relying on panic recovery or destructor cleanup
are not suited to this profile. Dependency-side audit (`cargo tree -p trit-cli -d --locked`): current duplicate versions mainly come from old `varisat 0.2.2`
bringing `itoa 0.4.8`, `syn 1.0.109/2.0.119` (the rest of the trunk uses `itoa 1.0`, `syn 3.0`); they are all pulled in by the optional
`trit-circuit/sat` chain, and directly deleting/replacing the SAT solver is riskier than beneficial, so this time only record without touching the dependency graph.

### 10.3 Release binary size gate (landed 2026-12-17)

`release.yml`'s three-platform `dist` builds run `scripts/release_size.py check` after packaging: reads
`scripts/release_size_baseline.json`, compares uncompressed binary (`binary_bytes`) and compressed archive
(`archive_bytes`): binary above baseline fails immediately; archive above baseline warns first, and fails only when exceeding the 4 KiB compression/metadata jitter
tolerance. Build time (`build_seconds`) and size are written together into
`artifacts/release-size-<asset>.json` and kept as an artifact for 7 days; above 1.5× baseline only warns,
avoiding false failures from runner jitter. User-facing Releases still only collect `trit-*` archives; size reports are not published externally.

The baseline is three-platform `dist` measured values (2026-12-16 workflow_dispatch):

| Platform | Binary (uncompressed) | Archive (compressed) | Build time |
|---|---:|---:|---:|
| `x86_64-unknown-linux-gnu` | 4,344,456 B | 1,853,263 B | 55 s |
| `x86_64-pc-windows-msvc` | 4,977,664 B | 1,899,344 B | 118 s |
| `aarch64-apple-darwin` | 3,540,832 B | 1,627,565 B | 115 s |

When intentionally increasing artifacts, use `python scripts/release_size.py record ...`
to update the platform; the change appears in the PR diff. `release_size.py --self-test` and `validate` both run in
CI's release-preflight job and `release.yml`'s guard (gate: `scripts/release_size.py`).
Even when `check` fails it writes `--out`, so actual size and delta can be seen directly from the artifact.

### 10.4 Linker trimming and fat LTO experiments (2026-12-17, record only, default profile unchanged)

The goal is to measure whether linker arguments and LTO profiles can further shrink `trit` without changing runtime semantics or the default `dist`.
All variants output the version normally (`trit 0.12.0`); locally `cargo test -p trit-cli --locked`
also all passed. CI numbers come from temporary-workflow cold builds without `release.yml`'s path remapping applied, so absolute values differ from §10.3
by a few hundred bytes; only same-batch relative differences and durations matter:

| Platform / environment | Variant | Binary | vs `dist` | Build time |
|---|---|---:|---:|---:|
| local `x86_64-pc-windows-gnu` (rustc 1.100.1) | `dist` baseline | 4,171,264 B | — | 56.1 s (delete exe and relink 0.8–1 s) |
| same | `rust-lld` (`-C link-arg=-fuse-ld=lld`) | 4,174,336 B | +3,072 B (+0.07%) | 70.0 s (relink 0.98 s) |
| same | `dist-fat` (`inherits = "dist"; lto = "fat"`) | 3,986,432 B | −184,832 B (−4.43%) | 75.9 s |
| CI `x86_64-unknown-linux-gnu` | `dist` baseline | 4,345,224 B | — | 69 s |
| same | `dist-fat` | 4,135,512 B | −209,712 B (−4.83%) | 66 s |
| CI `x86_64-pc-windows-msvc` | `dist` baseline | 4,979,200 B | — | 119 s |
| same | `/OPT:REF /OPT:ICF` | 4,979,200 B | 0 B (0%) | 130 s |
| CI `aarch64-apple-darwin` | `dist` baseline | 3,540,832 B | — | 91 s |
| same | `-dead_strip` | 3,540,832 B | 0 B (0%) | 100 s |

Conclusions:

- **Linker trimming items give no extra benefit**: Linux rustc default link args already include `-Wl,--gc-sections`
  (verifiable with `rustc --print link-args --target x86_64-unknown-linux-gnu`; passing bare
  `-C link-arg=--gc-sections` in the experiment gets rejected by cc as a driver argument, which is a wrong invocation rather than a failed benefit); MSVC's
  `/OPT:REF /OPT:ICF` and macOS's `-dead_strip` leave byte counts completely unchanged, showing the default flow already enables equivalent trimming.
  Windows GNU with rust-lld is instead slightly larger and slower to build, not adopted.
- **fat LTO has a stable but limited size benefit**: about −4.4%–−4.8% on both Windows GNU and Linux (185–210 KB),
  does not change runtime semantics, but release builds are more memory/link-time hungry (local Windows GNU build 56→76 s; CI durations subject to runner
  fluctuation, Linux's 69 s / 66 s cannot be taken as faster). The benefit is not enough to add a long-term optional profile;
  this time only record, do not change `Cargo.toml` or the default `dist`; for extreme size there is already `dist-min` with semantic costs (§10.2).

## 11. Verilog truth table: row-by-row scalar → 64-row bit-parallel (landed 2026-12-10)

**Symptom**: for the same 3ⁿ truth table, the `.tri` expression path needs only **0.07s** for 12 variables / 531,441 rows;
the Verilog netlist path needs **4.97s** for 8 inputs / 256 gates, **45.38s** for 10 inputs / 256 gates,
extrapolating by `3^n × 门数` gives **3–4 minutes** for 12 inputs. Larger gate counts just "explode".

**Root causes** (not "three-valued arithmetic is slow", but three repeated bills):

1. `trit-build::verilog::load` calls `propagate` once per row, so
   `validate + is_acyclic + topological_order` is rerun `3^n` times;
2. The old `topological_order` implementation repeatedly did `order.contains(i)` over all unsorted gates in a `while`,
   so n gates meant O(n²) string comparisons;
3. `propagate` builds a `BTreeMap<String, Ternary>` signal table and a per-gate
   `BTreeSet<String>` origins on every row — as row count rises, allocation and string comparison become the main cost.

**Fix**:

- `trit-circuit` adds `simulate_output` / `simulate_outputs`: one `validate` + one
  Kahn topological sort, compiling the netlist into "indices + 9-entry LUT"; simulation works in **64-row blocks**, each signal
  packed into `pos` / `neg` two `u64` bit planes. Memory depends only on signal count
  (`16 B × 信号数`), not row count; 12 inputs / 5,000 gates peak **20 MB**.
- `topological_order` becomes Kahn: names are looked up only once when building the graph, then everything goes by index, O(n + e).
- `trit-build::verilog::load` switches to the bit-parallel table; `cross_check`'s expression side also switches to
  `bitplan::table`, no longer building an `Assignment` scalar eval per row.
- Row order keeps the same policy as `bitplan`: code is base-3, first primary input is the lowest digit,
  0 / 1 / 2 = False / Unknown / True.

**Readings** (2-core Linux VM / 3 GB, release; `--force --no-cache`; after is median of 5 rounds, before is single run):

| Scenario | Before | After | Speedup |
|---|---|---|---|
| 8 inputs / 256 gates | 4.97s | **0.011s** | 452× |
| 10 inputs / 256 gates | 45.38s | **0.017s** | 2,669× |
| 12 inputs / 128 gates | not finished (extrapolated 3–4 minutes) | **0.061s** | — |
| 12 inputs / 2,000 gates | infeasible (`3^n × 门数`) | **0.176s** | — |
| 12 inputs / 5,000 gates | infeasible | **0.439s** | — |

- Correctness: the 8-input / 256-gate `truth.tritbin` SHA-256 is byte-identical to before
  (`164f1a1b3b7c61fc`); `trit-circuit` adds tests comparing line by line with `propagate` for 1–5 inputs, multiple gate chains, three semantics;
  `trit-build` full tests pass.
- Reproduction: `cargo test --release -p trit-build --test build_lower -- --ignored --nocapture bench_verilog_table`
  prints the 12-input / 256-gate wall time; manual policy in the command above this section's table.

**Boundaries and negative results (cannot casually claim "everything got faster")**:

- Bit-parallel covers only the "full 3ⁿ table"; the build limit is still 12 variables; `MAX_BUILD_VARS` was not relaxed.
- `trit-circuit::analyze` and `detect_faults` already switched to bit-parallel output-domain enumeration in #1210;
  the 10-input limit is unchanged; fault-injection `2^n × 故障数` was changed to "block-outer + fanout cone" in §12,
  but deep-chain shapes (every gate leads to a primary output) gain only about 1.8×.
- `--verify-hdl`'s iverilog true simulation is external event-driven simulation; full 531,441 rows are still slow
  (release 8.06s); added `TRIT_HDL_SAMPLE=N` sampling, at N=256 **0.286s (about 28×)**,
  but the default is still full, and sampling cannot replace full verification.
- The above readings come from a 2-core VM and cannot be directly extrapolated to a 24-core host; the bit-parallel speedup mainly comes from removing
  `3^n` repeated validation/sorting and string allocation, an algorithmic-level gain; the HDL sampling speedup comes from running fewer rows,
  not the same kind of acceleration.

## 12. Fault injection: full-table recompute → block-outer + fanout cone (landed 2026-12-10)

**Symptom**: `analyze`'s output-domain enumeration is already bit-parallel (#1210), but stuck-at judgement still recomputes
the whole netlist for each "pin × polarity × each 64-row block": `2 × 引脚数 × 块数` full simulations,
and each block re-lays the input planes. On a 10-input / 3000-gate random netlist, `analyze_faults` takes 3.05s,
layered netlist 3.95s, most of the time spent outside the fanout cone unrelated to the fault.

**Fix** (`crates/trit-circuit/src/circuit/sim/table/fault.rs`, split out from `analysis.rs` —
which had hit the module budget of 180 lines):

- **Block outer**: each block lays inputs once and computes the baseline once, keeping the whole plane as the rollback base;
  the fault loop moves inside the block, `witness` still takes the first by mask ascending, judgement policy unchanged.
- **Cone recompute**: reverse topological order builds a fanout-cone bitset per gate (`gates × ceil(gates/64)` u64s,
  above 64 MiB automatically falls back to the coarse mode "recompute from the fault gate to the end"). A fault recomputes only gates in the cone,
  gates outside the cone keep baseline values; recomputed signals are recorded in `dirty`, rolled back slot by slot before the next fault.
- **Dead logic**: for gates not leading to any primary output, the cone is just itself — its output must still be computed (determines
  `redundant_inputs`), but the whole downstream chain need not be computed.
- `same_gate` (whether both polarities are isomorphic at this gate's output) and redundancy judgement stay as before; `witness`, `reason`
  values are bit-for-bit identical to the old implementation.

**Readings** (local 24-core Windows, release, 10 inputs, `analyze_faults` run alone,
`cargo run --release -p trit-circuit --example fault_bench`):

| Shape | Gates | Before | After | Speedup |
|---|---|---|---|---|
| chain (each gate eats the previous) | 1,001 | 0.435s | **0.194s** | 2.2× |
| chain | 3,001 | 3.537s | **2.020s** | 1.8× |
| random fan-in | 1,001 | 0.291s | **0.005s** | 58× |
| random fan-in | 3,001 | 3.053s | **0.019s** | 161× |
| layered 10×300 | 3,001 | 3.954s | **0.027s** | 146× |
| layered 20×150 | 3,001 | 3.854s | **0.159s** | 24× |

CLI end-to-end (`trit circuit <netlist> --from text --format json`, including 3^n output domain and JSON):

| Netlist | Before | After |
|---|---|---|
| chain 10 inputs / 1,000 gates | 0.57s | **0.32s** |
| layered 10×20×50 (1,000 gates) | 0.39s | **0.10s** |
| random fan-in 10 inputs / 1,000 gates | 0.36s | **0.07s** |

**Correctness**:

- New unit test `fault_report_matches_scalar_simulation`: replace pins with constants and rebuild the circuit,
  run scalar `propagate` per mask, independently compute witness / observable / redundancy, and cross-check every entry with the bit-parallel result;
  covers 4 random netlists × Kleene / Łukasiewicz / Bochvar three semantics.
- The JSON outputs of the three CLI netlists above are **SHA-256 byte-identical** to before (including each fault's
  witness, reason, and `redundant_inputs`).

**Boundaries (cannot casually claim "everything got faster")**:

- Deep-chain shapes gain only 1.8–2.2×: every gate on the chain leads to a primary output, the cone is the whole suffix, all that can be saved is
  "recompute outside the cone" and "lay inputs once per block". Going faster requires changing judgement policy (e.g. fault-list propagation),
  outside this cut's scope.
- The cone bitset costs `O(门数²/64)` memory (about 1.1 MB for 3,000 gates); huge netlists take the coarse mode, slower but not wrong.
- The 10-input limit is unchanged; `2^n` behaviour surface was not relaxed.

## 13. Local dev fast lane: `scripts/dev.py` (landed 2026-12-17)

Common local checks no longer rely on hand-assembling `cargo clippy -p ...` / `cargo nextest run -p ...`, nor stuffing aliases into
`.cargo/config.toml` (occupied by the local hook and `.gitignore`):

```bash
python scripts/dev.py fast            # 用 ci_scope 算受影响 crate，跑 fmt -> clippy -> nextest
python scripts/dev.py fast --base <sha> --dry-run
python scripts/dev.py ci              # 全工作区 fmt / clippy / nextest + doctest
python scripts/dev.py scope --json    # 只看作用域决策，不跑 cargo
```

- **Same ruler for scope**: directly reuses `scripts/ci_scope.py`'s `load_graph` / `decide` /
  `NEUTRAL_DIRS`; the change set includes `base...HEAD` committed diff plus staged, unstaged, and untracked files;
  without `--base`, takes the merge-base of `HEAD` and `origin/main` (or `main` if absent). If base cannot be found and there are no working-tree changes, conservatively full; if the dependency graph cannot be read, also fall back to full.
- **Order and policy**: `fmt` runs per-package `cargo fmt -p <pkg> -- --check` like ci.yml (on Windows
  `cargo fmt --all` hits the CreateProcess command-line limit, measured os error 206); `clippy` is
  `--all-targets --locked -- -D warnings` (with `-p` list when narrowed, `--workspace` when full);
  `nextest` is `cargo nextest run --locked`. `trit-parts`'s 8 verification bins carry
  `required-features = ["verify-tools"]`, `trit-ops`'s 4 tool bins carry
  `required-features = ["bench-tools"]`, so full clippy/nextest automatically includes
  `--features trit-parts/verify-tools,trit-ops/bench-tools` (when narrowed and including the corresponding crate, only that feature),
  avoiding skipping in-bin unit tests.
  Any step failure stops immediately and propagates the non-zero exit code.
- **ci mode**: ignores diff scope, runs the same three gates over the whole workspace plus `cargo test --workspace --locked --doc`
  (nextest does not run doctests). It is a local Rust compile/test snapshot, not a replacement for CI's prove / mutation /
  docs gates; `fast` skips Rust gates when `ci_scope` decides `only_docs`, and if scripts are changed and referenced by a crate,
  it still conservatively falls back to full per `ci_scope` rules.
- **Lightweight gates for non-Rust changes (added 2026-12-17)**: before Rust gates, `fast` runs Python gates by change surface —
  docs/`*.md`/`changelog.d` changes run `docs_hygiene.py`、`doc_gate.py`、`doc_pointers.py`;
  `scripts/**` changes run `test_surface.py`; `.github/workflows/**` changes run `ci_integrity.py`;
  when multiple classes change, run all in docs → test-surface → workflow order (when only docs/scripts/workflow change, nothing is left unchecked because Rust gates are skipped). `ci` mode still runs only the four Rust gates, not these Python gates.
- **No config written**: commands are executed directly by the script from argv lists, portable across Windows / Linux / macOS; writes no
  `.cargo/config.toml`, and does not change the existing `scripts/trit-build-fast.sh` single-package entry.

Validation: `python scripts/dev.py --self-test` (22 items: order, per-package fmt, narrowed/full commands, ci doctest,
verify-tools / bench-tools triggering, docs/scripts/workflow Python gate triggering and order, fail-fast, temp git repo base/change set/staged/untracked/invalid rev);
`python scripts/dev.py ci --dry-run` checks the four full gates. `ci.yml`'s check job unconditionally runs this self-test;
script mutations 11/11 killed.

## 14. Compile-time investigation: `cargo build --timings` (2026-12-17)

Purpose: find the slowest compile units and link phase of a full workspace build, and judge whether any heavy crate or unnecessary feature branch is worth splitting. This section only records measurements and candidate directions, without changing default profiles, dependencies, or runtime semantics.

Environment and command: Intel Ultra 7 270K Plus (24 logical cores), rustc 1.100.1, host/target `x86_64-pc-windows-gnu`; separate empty target dir, `cargo build --workspace --locked --timings` (dev profile, incremental on). Wall 99.7s, 256 units, max concurrency 25, HTML report unit time total 1996.5s (cumulative time, not wall time).

| Dimension | Measured reading |
| --- | --- |
| all units | 256 / 1996.5s |
| 47 `bin` link units | 890.8s, 44.6% of cumulative unit time; individual 7.1s–33.6s, mean about 19.0s |
| slowest single compile unit | `windows-sys 0.61.2` 63.5s (frontend 2.2s / codegen 61.3s; 8 Win32 features) |
| slowest local crate | `trit-immune` 34.3s (FE 6.8 / CG 27.5, features `default,full`); `trit-circuit` 33.7s (4.8 / 28.9, `default,sat`); `trit-parts` lib 33.2s (5.1 / 28.1); `trit-orch` 32.0s, `trit-ops` 30.4s, `trit-net` 30.1s, `trit-wspace` 29.5s, `trit-schedule` 28.2s |
| slowest link unit | `trit-cli` `trit` 33.6s; `trit-build` 33.1s; `pwaudit` 32.6s; `trit-data` 30.4s; `trit-orch` 29.7s; `trit-redteam` 28.8s; `trit-unsafe` 27.0s; `trit-re` 24.9s |
| aggregated by crate | `trit-parts` 15 units total 319.4s, of which 14 bin links 286.2s (32.1% of all bin link time, 14.3% of whole-build unit time); `trit-ops` 4 units 93.8s; `trit-codec` 3 units 61.2s; `pwaudit` 2 units 44.6s |

Conclusions and candidate directions (raw investigation record; the trit-parts / trit-ops parts have already landed in §14.1 / §14.2):

- **The largest structural cost is linking 47 binaries, not any library's codegen.** The 47 `bin` link units account for about 45% of cumulative unit time, and are mutually independent, hard to fully flatten even on 24 cores; the tail of a clean build is mainly waiting on linking.
- **`trit-parts` deserves a separate look.** Its 14 bins each link in 7s–25s, most of them `parts-*-verify` checking tools. Could evaluate turning pure verification tools into `examples/` (`cargo build --workspace` does not build examples by default) or merging into subcommands; `trit-ops` benchmark tools like `bench_tryte` / `scorecard` are similar. This changes CLI or script invocation, so worth first inventorying tests / CI / doc references, then experimenting separately, not mixed into this investigation.
- **`windows-sys` is the slowest single point, but the feature surface is already narrow.** Only 8 Win32 features, mainly from the clap/anstream chain, `tempfile`, `trit-fsguard` (dev dependency), and `trit-mmap`; `trit-build` already uses minimal clap. Could audit whether other CLI crates can similarly narrow clap default features, but the benefit only affects the first cold build, and CLI help/colouring behaviour changes must be guarded against; record first, do not change.
- **No obviously removable local feature.** `trit-immune`'s `default = ["full"]` and `trit-circuit`'s `sat` are the slowest local-crate sources, but the current default workspace build genuinely needs these capabilities (`trit-immune`'s bins also carry `required-features = ["full"]`), so changing default features for timings numbers is not worthwhile.
- **What is not done:** do not tune the dev profile's `opt-level` / `debug`, do not change runtime semantics for timing results; `incremental` re-measurement and adjustment in §15. Do not make sccache the local default (it complements CI `rust-cache`, see §8).

### 14.1 trit-parts bin consolidation (landed 2026-12-17)

Inventory of the 14 default bins' reference surface: `parts-cli` / `parts-guard` are depended on by crate tests and scripts; `parts-depth-verify` / `parts-extract-verify` / `parts-verify` are invoked directly by `scripts/depth_sweep.py`、`scripts/depth_catalogue.py` by executable name (scripts assume they are found in `target/release` after `cargo build --release`); `parts-depth-unet` stays default for now. The remaining 8 asset/scene/object/GLB/preview verifiers (`parts-asset-verify`、`parts-splat-verify`、`parts-scene-verify`、`parts-objects-verify`、`parts-compose-verify`、`parts-preview-verify`、`parts-glb-verify`、`parts-objectmesh-verify`) are referenced by no script, CI, or tool, but contain 27 unit tests inside the bins (nextest measured 326→353), so they cannot be deleted or turned into `examples/` (measured: nextest does not collect unit tests inside examples).

Landed solution: add `verify-tools` feature; those 8 bins get `required-features = ["verify-tools"]`; default `cargo build --workspace` no longer links them, use `cargo build -p trit-parts --features verify-tools` when needed. CI's clippy / nextest / test (including MSRV job) and `scripts/dev.py` explicitly add `--features trit-parts/verify-tools` when scope includes `trit-parts` or is full, so in-bin unit tests still run.

Measurement (same machine, separate empty target, `cargo build --workspace --locked --timings`): baseline 256 units, cumulative 1159.8s, 47 bin links 392.5s, trit-parts 14 bins 126.9s, wall 61.8s (re-run 79.9s); with `verify-tools` off by default 248 units, cumulative 920.3s (-239.5s, -20.6%), 39 bin links 304.5s (-88.0s, -22.4%), trit-parts 6 bins 53.4s (-73.5s), wall 55.3s.

### 14.2 trit-ops tool bin consolidation (landed 2026-12-17)

Inventory: `trit-ops` has 4 default tool bins — `bench`、`bench_affinity`、`bench_tryte`、`scorecard` (the latter two auto-discovered from `src/bin/`). No script/CI invokes them by executable name: `bench` appears only in README / `tools/thread-sweep.ps1` as a manual reproduction command, `scorecard` generates `docs/reference/SCORECARD.md`, `bench_affinity` / `bench_tryte` are only reproduced in `docs/research/`. The 4 bins contain 13 unit tests (nextest 147→160: bench 0, bench_affinity 2, bench_tryte 5, scorecard 6), so they cannot be turned into `examples/` losing tests.

Landed solution: add `bench-tools` feature; the 4 bins get `required-features = ["bench-tools"]`; default `cargo build --workspace` no longer links them, use `cargo run --release -p trit-ops --features bench-tools --bin bench` when needed (README / thread-sweep / SCORECARD / research reproduction commands updated with the feature). CI's clippy / nextest / test (including MSRV job) and `scripts/dev.py` explicitly add `--features trit-ops/bench-tools` when scope includes `trit-ops` or is full, so in-bin unit tests still run.

Measurement (same machine, separate empty target, `cargo build --workspace --locked --timings`): before gating 249 units / 40 bin links, trit-ops 5 units total 34.2s (of which 4 tool bins 28.67s: bench_affinity 7.67s, bench_tryte 7.05s, bench 7.01s, scorecard 6.94s; lib 5.47s); with `bench-tools` off by default 245 units / 36 bin links, trit-ops only lib 5.27s (-28.9s). Wall 73.9s→54.5s, but shared-unit absolute times fluctuate with machine load (windows-sys 59.0s→41.9s), so the wall delta is not attributed on its own; the structural benefit is a stable 4 fewer compile units and 4 fewer bin links.

### 14.3 Remaining default bin inventory (2026-12-17)

After `bench-tools` gating, the default build has 245 units / 36 bins (link cumulative 211.1s); only the following 4 crates have multiple bins, the other 24 crates have 1 default bin each (about 139.7s total):

| crate | default bins | link total | follow-up judgement |
| --- | --- | ---: | --- |
| `trit-parts` | `parts-cli`、`parts-depth-unet`、`parts-depth-verify`、`parts-extract-verify`、`parts-guard`、`parts-verify` | 28.3s | first 5 referenced by scripts/tests; `parts-depth-unet` already gated by `train-tools` (§20) |
| `trit-codec` | `trit-codec`、`codec_verify` | 18.9s | `codec_verify` already gated by `verify-tools`, ci.yml ternary-specific step enabled in sync (§20) |
| `trit-train` | `train-bench`、`shape_bench` | 17.7s | `train-bench` / `shape_bench` already gated by `bench-tools` (§20) |
| `trit-texture` | `trit-texture`、`gguf-to-mod` | 6.5s | `gguf-to-mod` already gated by `gguf-tools` (§20) |

## 15. Incremental build anomaly re-measurement and disabling dev incremental (2026-12-17)

Background: §14 recorded the anomaly where incremental rebuild wall time after touching `trit-core` exceeded a clean build. This round re-measured with two separate empty target dirs, plus a `CARGO_INCREMENTAL=0` control.

Environment: Intel Ultra 7 270K Plus (24 logical cores), rustc 1.100.1, host/target `x86_64-pc-windows-gnu`; command `cargo build --workspace --locked --timings`.

| Config | Clean-build wall / unit cumulative | After touching `crates/trit-core/src/lib.rs` wall / rebuilt unit cumulative |
|---|---|---|
| default dev (incremental on) | 64.2s / 256 units / 1248.3s | 102.9s / 78 units / 2047.4s |
| `CARGO_INCREMENTAL=0` | 38.6s / 256 units / 611.9s | 21.8s / 78 units / 386.2s |

- Reproduction is stable: in incremental mode a clean build roughly doubles per-crate time (windows-sys 39.0s vs 24.1s, trit-parts 32.5s vs 8.35s); after touching, there really are only 78 dirty units (30% of 256), but trit-orch 73.9s, trit-parts 67.5s, trit-re 65.5s, trit-data 65.4s, trit-circuit 64.5s, trit-wspace 62.8s, trit-immune 62.0s, cumulative 2047.4s, so small changes are actually slower than a full rebuild.
- Root cause is not the number of recompiled dependencies, but that on this machine/toolchain rustc incremental mode itself roughly doubles compile and link time per dirty unit; with incremental off the same 78 dirty units take only 21.8s.
- Decision: `[profile.dev]` explicitly `incremental = false`, without changing `debug` / `opt-level` or artifact semantics; for local incremental needs override with `CARGO_INCREMENTAL=1`, `profile.lean` stays explicitly off. CI job env already sets `CARGO_INCREMENTAL=0`, consistent with the local default policy.
- Report files: `cargo-timing-20261217T021706765Z-c7695d48cf39e943.html` (incremental clean), `cargo-timing-20261217T021816117Z-c7695d48cf39e943.html` (incremental touch), `cargo-timing-20261217T022031608Z-c7695d48cf39e943.html` (non-incremental clean), `cargo-timing-20261217T022110190Z-c7695d48cf39e943.html` (non-incremental touch).

## 16. clap / windows-sys feature-surface audit (2026-12-17)

Inventory: besides `trit-build` which already uses minimal clap, 5 crates remain (`trit-cli`、`trit-procscan`、`trit-re`、`trit-redteam`、`trit-unsafe`) declaring `clap = { version = "4.6.7", features = ["derive"] }`, which defaults to `std` / `color` / `help` / `usage` / `error-context` / `suggestions`. In the workspace build `windows-sys 0.61.2` uniformly enables 8 Win32 features; `Win32_System_Console` comes from clap → anstream → anstyle-query / anstyle-wincon, the rest pulled by `tempfile`、`trit-fsguard`、`trit-mmap` and other paths.

Isolated prototype (same worktree as §15, `CARGO_INCREMENTAL=0`, separate empty target): changing these 5 crates' clap to `default-features = false` + `["std", "derive", "help", "usage", "error-context", "suggestions"]`, then `cargo build --workspace --locked --timings`:

| Metric | Baseline | After narrowing clap |
|---|---|---|
| compile unit count | 256 | 248 (8 fewer: anstream / anstyle-query / anstyle-wincon etc.) |
| `windows-sys` compile time | 24.1s (8 Win32 features) | 15.85s (7, Win32_System_Console removed) |
| `clap_builder` / `trit-cli` | 4.21s / 11.96s | 3.15s / 8.24s |
| wall / unit cumulative | 38.6s / 611.9s | 33.0s / 606.6s |

Conclusion: narrowing affects only the first cold build (wall about -5.6s), at the cost of losing colour in these 5 CLIs' help / error output, a user-visible behaviour change; `windows-sys` itself is still pulled by `tempfile` / `trit-fsguard` / `trit-mmap` and cannot be eliminated via clap. So defaults stay unchanged, and the prototype manifest changes have been reverted.

## 17. trit-wspace integration-test target merge pilot (2026-12-18)

Background: Cargo by default treats each top-level `tests/*.rs` file as a separate integration-test binary; `trit-wspace/tests` alone has 106 (plus `trit-cli` 56, `trit-build` 33 untouched this round). Each test binary independently links the same library, dependencies, and line tables, the main duplicate cost in `cargo test` / nextest and `rust-cache` size.

Landed solution: `crates/trit-wspace/Cargo.toml` sets `autotests = false`, and under `tests/groups/` merges by domain into 9 explicit `[[test]]` targets (`wspace_core` / `wspace_diff` / `wspace_plan` / `wspace_weights` / `wspace_format` / `wspace_wsp` / `wspace_analyze` / `mcp` / `redteam`) via `#[path = "../<原文件>.rs"] mod ...;`; `lock` / `lock_age` / `lock_hardlink` keep their original target names and shared `common` fixture, so `--test mcp` / `--test redteam` / `--test lock` reproduction commands in docs still run directly. Test files themselves have zero changes; module paths just gained a group prefix.

Measurement (same machine Intel Ultra 7 270K Plus 24 logical cores, rustc 1.100.1, host/target `x86_64-pc-windows-gnu`; two separate empty targets, command `cargo test -p trit-wspace --no-run --locked`; wall and size baseline b4039a2d, after rebase to e3ea46cc #1609's new `redteam_round7` is merged into the `redteam` group):

| Metric | Before (106 integration targets) | After (12 integration targets) |
|---|---|---|
| clean-build wall | 83.9s | 27.3s (-67.5%) |
| total target size | 3708.2 MB | 1656.9 MB (-55.3%) |
| trit-wspace output exe count / size | 140 / 2985.7 MB | 46 / 934.5 MB (-68.7%) |
| nextest suite count | 108 | 14 |
| nextest total tests | 749 | 749 |
| actual `cargo nextest run -p trit-wspace --locked` | — | 738 passed / 11 skipped (e3ea46cc baseline) |

Next, the same method can continue consolidating `trit-cli` (56) and `trit-build` (33); this round only does the `trit-wspace` pilot, without mixing other crates.
## 18. trit-cli integration-test target merge (2026-12-18)

Background: following the `trit-wspace` pilot (§17), `crates/trit-cli/tests` has 56 top-level integration test files; Cargo by default treats each file as an independent test binary, repeatedly linking the same `trit` dependencies and line tables.

Landed solution: `crates/trit-cli/Cargo.toml` sets `autotests = false`, and under `tests/groups/` merges by domain into 8 explicit `[[test]]` targets (`cli_core` / `cli_cert` / `cli_prove_core` / `cli_prove_auto` / `cli_prove_cert` / `cli_prove_check` / `cli_prove_modn` / `cli_prove_witness`), included via `#[path = "../<原文件>.rs"] mod ...;`. Original test files and assertions unchanged; several files each have `#[path = "support/bin.rs"] mod bin;`, and the wrapper top level uses `#![allow(clippy::duplicate_mod)]` to note this intentional in-group duplicate inclusion. Total tests stay 321 (8 integration targets + unit tests).

Measurement (same machine Intel Ultra 7 270K Plus 24 logical cores, rustc 1.100.1, host/target `x86_64-pc-windows-gnu`; two separate empty targets, command `cargo test -p trit-cli --no-run --locked`):

| Metric | Before (56 integration targets) | After (8 integration targets) |
|---|---|---|
| clean-build wall | 69.7s | 33.4s (-52.1%) |
| total target size | 779.9 MB | 410.3 MB (-47.4%) |
| exe count / size under `debug/build/trit-cli` | 58 / 503.5 MB | 10 / 134.1 MB (-73.4%) |
| nextest suite count | 57 | 9 |
| nextest total tests | 321 | 321 |
| actual `cargo nextest run -p trit-cli --locked` | — | 321 passed / 0 skipped, 20.0s |

Next, the same method can continue consolidating `trit-build` (33 integration test files).

## 19. trit-build integration-test target merge (2026-12-18)

Background: following `trit-wspace` (§17) and `trit-cli` (§18), `crates/trit-build/tests` has 33 top-level integration test files (several also carry `mod common;` and their own subdirectory regression modules); Cargo by default treats each top-level `.rs` as an independent test binary.

Landed solution: `crates/trit-build/Cargo.toml` sets `autotests = false`, and under `tests/groups/` merges by domain into 6 explicit `[[test]]` targets (`build_core` / `build_artifacts` / `build_cache` / `build_backends` / `build_lower` / `build_machines`), included via `#[path = "../<原文件>.rs"] mod ...;`; all 33 files belong exactly once. `build_artifacts` and `build_cache` have multiple original files each with `mod common;`, and the wrapper top level uses `#![allow(clippy::duplicate_mod)]` to note the intentional duplicate inclusion. Original test assertions unchanged; only the reproduction command comment at the top of `tests/bench_verilog.rs` was updated; total tests stay 264 (260 run + 4 skipped, 6 integration targets + unit tests).

Measurement (same machine Intel Ultra 7 270K Plus 24 logical cores, rustc 1.100.1, host/target `x86_64-pc-windows-gnu`; two separate empty targets, command `cargo test -p trit-build --no-run --locked`):

| Metric | Before (33 integration targets) | After (6 integration targets) |
|---|---|---|
| clean-build wall | 21.0s | 15.4s (-26.7%) |
| total target size | 415.2 MB | 208.0 MB (-49.9%) |
| exe count / size under `debug/build/trit-build` | 35 / 298.9 MB | 8 / 91.8 MB (-69.3%) |
| nextest suite count | 34 | 7 |
| nextest total tests | 264 (260 run + 4 skipped) | 264 (260 run + 4 skipped) |
| actual `cargo nextest run -p trit-build --locked` | — | 260 passed / 4 skipped, 53.2s |

Next, continue auditing other crates with many top-level test files (such as `trit-data`、`trit-ops` etc.).

## 20. Remaining tool bin gating: trit-train / trit-codec / trit-parts / trit-texture (2026-12-18)

Background: after the §14.3 inventory, the default build still had 36 bins; this round closes 5 tool/experimental bins with confirmed reference surfaces using `required-features`, deleting no code or unit tests.

Landed solution:
- `trit-train` adds `bench-tools` feature: `train-bench` (`src/bin/bench.rs`) and `shape_bench` (`src/bin/shape_bench.rs`, explicit `[[bin]]` added) get `required-features = ["bench-tools"]`; README / `HANDOFF-BITPLANE-BACKWARD-FRONTEND.md` / `docs/handoff/bitplane-backward-metrics.json` reproduction commands add `--features bench-tools` in sync.
- `trit-codec` adds `verify-tools` feature: `codec_verify` gets `required-features = ["verify-tools"]`; `ci.yml`'s ternary-specific verification step changes to `cargo run --locked -q -p trit-codec --features verify-tools --bin codec_verify -- --corpus target/ternary-corpus`, and `TERNARY-AUDIT.md`'s reproduction command adds the feature in sync; the bin's 10 unit tests are still kept by CI / `scripts/dev.py` enabling `verify-tools` explicitly when scope includes `trit-codec` or full.
- `trit-parts` adds `train-tools` feature: `parts-depth-unet` gets `required-features = ["train-tools"]`; the other 5 default bins are still used by scripts/tests/CLI and stay default.
- `trit-texture` adds `gguf-tools` feature: `gguf-to-mod` gets `required-features = ["gguf-tools"]`; `TTX.md` and the bin's header comment add the feature in sync.
- `ci.yml`'s clippy / nextest / MSRV test and `scripts/dev.py`'s `TOOL_FEATURES` uniformly forward `trit-parts/verify-tools,trit-parts/train-tools,trit-ops/bench-tools,trit-train/bench-tools,trit-codec/verify-tools,trit-texture/gguf-tools`; `scripts/dev.py --self-test` 22/22 passed.

Measurement (same machine Intel Ultra 7 270K Plus 24 logical cores, rustc 1.100.1, host/target `x86_64-pc-windows-gnu`; two separate empty target dirs, `cargo build --workspace --locked --timings -j 8`, baseline `4ac2c0cd`):

| Metric | Before gating | After gating |
|---|---|---|
| total compile units | 245 | 240 (-5) |
| default bin link units | 36 | 31 (-5: `train-bench` / `shape_bench` / `codec_verify` / `parts-depth-unet` / `gguf-to-mod`) |
| bin link cumulative time | 99.4s | 89.9s (-9.5s; affected by machine load noise) |
| all-unit cumulative time | 361.0s | 328.2s (-32.8s, includes machine load fluctuation, not attributed alone) |
| clean-build wall | 48.4s | 48.2s (shared dependencies dominate, wall difference within noise) |

The structural benefit is a stable 5 fewer bin compile/link units; when these tools are needed, just add the corresponding feature explicitly.

## 21. `CARGO_PROFILE_TEST_DEBUG=0` and local sccache A/B (2026-12-18 experiment record)

### 21.1 Disabling debug info for test targets

Subject: `trit-cli`, clean target dir, `-j 8`, default `debug = 2` vs `CARGO_PROFILE_TEST_DEBUG=0`.

| Metric | Default `debug = 2` | `CARGO_PROFILE_TEST_DEBUG=0` |
|---|---:|---:|
| clean-build wall | 68.7s | 21.9s (-68.1%) |
| total target size | 410.3 MB | 313.3 MB (-23.6%) |
| total size of 10 test exes | 134.1 MB | 61.1 MB (-54.4%) |

Cost: test binaries no longer carry DWARF debug info, so source line numbers / backtrace debugging on test failure get worse. So only record the experiment, do not change default profile / CI config.

### 21.2 Local sccache A/B (not made default)

Environment: sccache 0.19.0, rustc 1.100.1, separate empty target and separate sccache cache dir, target on E drive (not using C/F drives).

- Cold cache `-j 8`: failed (exit 101, `cache_errors` Rust=1, `compile_fails`=10, metadata stub / rlib errors and `STATUS_STACK_BUFFER_OVERRUN` appeared); lowering to `-j 4` incremental continuation took 14.0s and succeeded.
- After clearing target, warm cache `-j 4`: clean build 25.0s succeeded; cumulative requests 252 / executed 181 / hits 77 / misses 89 / writes 89.
- Control: same machine default without sccache, `-j 8` clean build 33.4s; without sccache `-j 4` clean build failed due to insufficient resources on this machine's 15.4 GiB physical memory / 31.4 GiB commit limit (rustc could not find std), so no same-concurrency clean control is available.
- Constraint: local cargo's default `rustc-wrapper` is the drive guard `cargo-drive-guard.exe`, which validates `--out-dir` then execs rustc; sccache cannot be chained without modification.

Conclusion: do not make local sccache the default. CI already has GHA sccache (historical Windows warm hit 89.16%, see §8); local cold cache is unstable and has wrapper chaining and memory constraints; keep the existing drive guard policy.