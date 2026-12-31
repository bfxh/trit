# Git Low-Conflict Plan (2026-11-29)

> Conclusion first: **do not switch VCS first, and do not stuff an AST into a database and then hope for automatic merging.**
> The first principle of low conflict is: **different agents do not write the same block at the same time; all merges are serial; formats themselves are mergeable.**
> Git still works for all three; what is missing is workflow and a claim gate, not a "more advanced version control system".

## 0. Conclusions

1. **Git / GitHub keep being the mainline and release surface.** Do not promote `trit-vcs` to default VCS, do not let it take over `main`.
2. **Build "write partitioning + merge queue" first, not semantic merging.** These two eliminate 80% of conflicts; semantic merging is the remaining 20% at an order-of-magnitude higher cost.
3. **One agent, one worktree; one task, one branch.** Multiple agents do not share a workspace, and do not repeatedly switch branches inside one worktree (gate: `scripts/worktree_guard.py`).
4. **Claim paths before writing.** Claims are fail-closed: paths already claimed by others are not written this round; TTL expiry releases automatically.
5. **Merges must be serial.** Use the GitHub merge queue, or an equivalent home-grown merge queue; "each rebases locally then merges simultaneously" is not allowed (gate: `scripts/gitflow.py`, `scripts/merge_gate.py`).
6. **Formats must be mergeable.** Append-only files use `merge=union`, machine baselines use deterministic JSON union; source code gets no union; lockfiles are not merged by hand.
7. **`trit-vcs` is only an R&D sidecar.** Its claims, hash chain, and structured conflict objects can be borrowed/piloted, but currently `publish=false`, not Git-compatible, network v0 without TLS, so unsuitable as the mainline.
8. **The language/compiler-artifact thread is separate.** If compiler artifacts become a database later, commit only "text objects with stable IDs + manifest" to Git, treat the database itself as a local cache that never enters Git.

---

## 1. Where conflicts actually come from

| Source | Typical symptom | Existing evidence | Priority |
|---|---|---|---|
| Multiple agents writing the same file in parallel | Both sides edit the same code, merge conflict | `docs/engineering/VCS-BRANCH-ISSUES.md` records multi-worktree/branch issues | P0 |
| Branch base drift | PR mixes in others' commits, `main..HEAD` becomes empty | ibid §1.5 | P0 |
| Merges not serial | Two PRs each green, main red after merging both | existing MERGE-POLICY only specifies verification, not a merge queue | P0 |
| Giant/generated files | One file has thousands of lines, any change collides | the repo already has many single-file modules and ledgers | P1 |
| Append-only files rewritten | CHANGELOG, baseline conflict every time main moves | `.gitattributes` already uses `merge=union` / `json-union`: CHANGELOG, three ratchet baselines, `scripts/mutants/*.json`, `.agent/checks/registry.json` all go through `scripts/merge_json_union.py`; doc tables and source code still manual | P1 |
| Lockfiles/formatting | `Cargo.lock`, `cargo fmt` overwrite each other | common | P1 |
| Semantic conflict | Both sides merge fine, but behavior is wrong together | no structured merging yet | P2 |

**Key judgment:** the first three are process problems solvable without changing VCS; the fourth and fifth are repository layout and merge drivers; only the last needs AST/object-level semantic merging.

---

## 2. Solution overview: four layers of low conflict

```text
L1 工作区隔离    一个 agent = 一个 worktree = 一个分支
L2 写入认领      写之前 claim 路径/glob；重叠 fail-closed
L3 合并串行      merge queue：rebase → CI → 一次合一个
L4 格式可合并     union / json-union / 稳定 ID / 生成物不进 Git
```

### L1: workspace isolation

Rules:

- Each agent opens an independent worktree from `origin/main`, branch name `agent/<agent-id>/<task-slug>`.
- One worktree checks out one branch only, never switches branch during the task.
- At task start run `git fetch origin`, then `git rebase origin/main`; rebase once more before finishing.
- Delete the worktree and local branch immediately after merge; do not accumulate "seemingly unmerged" leftover branches.
- Two agents must not share one working directory; do not modify files in someone else's worktree.

Command template:

```bash
git fetch origin
git worktree add -b "agent/<id>/<task>" "../wt/<id>-<task>" origin/main
cd "../wt/<id>-<task>"
git config rerere.enabled true
```

Wrap-up:

```bash
git fetch origin
git rebase origin/main
git push -u origin HEAD
# 开 PR；合并队列通过后：
git worktree remove "../wt/<id>-<task>"
# squash 合并后 git branch -d 可能报“未合并”，先按 PR=MERGED + head SHA 核对，
# 再 git branch -D；不要只看 git branch --merged。
git branch -D "agent/<id>/<task>"
```

### L2: write claims (claim)

This is the layer most like `trit-vcs`, but not turned into a new version control system, only a pre-write lock.

Minimum viable version (single machine, multiple agents):

- Put a JSON/SQLite file with an OS exclusive lock under `.git/trit-claims/`; not in the repository, no Git conflict.
- CLI: `trit-claim acquire --owner <id> --ttl 45m --path <path-or-glob>...`
- API: `acquire / renew / release / list`.
- Semantics:
  - Write claim and read claim are separate; reads do not block.
  - If two write claims' path sets intersect → later one fails, returning the holder and expiry time.
  - Expired claims are reclaimed automatically; after an owner crashes, wait at most TTL.
  - The tool layer checks the claim before every `write_file` / `apply_patch` / shell write; no claim is fail-closed.
- Multi-machine version: make the same API a small HTTP service with SQLite state; bind intranet/loopback only, Bearer + TLS by reverse proxy.

Boundaries:

- Claims only guard against "writing at the same time", not "writing wrong in sequence". The latter relies on tests and review.
- Claims do not chase global perfection; better false rejection than letting overlapping writes through.
- Claim records are not committed to Git; export event logs separately when audit is needed.

### L3: serial merges (merge queue)

Prefer GitHub merge queue (enabled in repo settings, with branch protection):

- Require PRs to pass required checks before entering the queue.
- The queue rebases PRs one by one onto current `main`, re-runs required checks, and merges only on success.
- Only one merge lands at a time; if the previous one fails, later ones re-queue.
- Direct push to `main` forbidden; admin bypass forbidden unless break-glass with a record (gate: `scripts/gitflow.py`, `scripts/hooks.py`).
- If the current repo plan has no merge queue, use the home-grown queue below; do not fall back to "everyone merges their own".

Equivalent without GitHub merge queue:

- One `merge-queue` bot / local script, running serially:
  1. `git fetch origin`
  2. `git rebase origin/main`
  3. run `cargo fmt --check`, `clippy`, `test`
  4. `git merge --ff-only` or `gh pr merge --rebase`
  5. on failure remove the PR from the queue and comment the reason
- Queue state can be a JSON file or SQLite; only one worker at a time.

Matching PR pre-check:

```bash
# 在 PR 分支上，先看能不能无冲突合进当前 main
git fetch origin
git merge-tree --write-tree origin/main HEAD
```

A non-zero return means conflict; rebase/resolve first, do not enter the queue.

### L4: mergeable formats

Pick a strategy per file type; do not use global `union` (merge driver: `scripts/merge_json_union.py`):

| File type | Strategy | Notes |
|---|---|---|
| Source `.rs` / `.py` / `.ts` | normal merge, no union | union would leave conflicting code from both sides |
| `CHANGELOG.md` | `merge=union` | only append whole blocks at the top; each PR changes a `changelog.d/<slug>.md` fragment (see below) |
| `scripts/*baseline.json`, `scripts/mutants/*.json`, `.agent/checks/registry.json` | `merge=json-union` | driver `scripts/merge_json_union.py`: ratchets take max/min; append-only lists merge three-way by name/id, unclear cases stay conflicts |
| Generated files | not committed, or `linguist-generated` + CI verification | generated conflicts have no semantics, just regenerate |
| `Cargo.lock` | not merged by hand | on conflict take one side then `cargo check` to regenerate; designate one owner |
| Binaries/databases | never in Git | `.wal`, `.sqlite`, CAS chunks, compiler-artifact databases are not committed |
| Compiled language artifacts | stable-ID text objects + manifest | see §5 |

Repository layout rules:

- One module one file; source files are bounded by `scripts/module_budget.py`'s 800-line budget (existing over-limit debt frozen, only decreasing); not split for Git, but for review and conflict isolation.
- CHANGELOG fragments: each PR writes one `changelog.d/<slug>.md` (one `###` section); at wrap-up `python scripts/docs_hygiene.py --fold` folds them into `## [Unreleased]`; `merge=union` is only a fallback.
- Generated code goes in `generated/`, CI checks "generated matches source", generated files are not merged as hand-written.
- Split large JSON into one record per file, or sort by stable key; do not put a whole database in one file.
- Formatting commits are separate batches; never mixed with logic changes in one PR.

---

## 3. Concrete rollout: which cuts first

### First cut (1–2 days, no product code change)

1. Finalize this document (`docs/engineering/GIT-LOW-CONFLICT.md`) from draft: nail down L1–L4 rules, branch naming, claim protocol, queue flow.
2. Add worktree helper script (planned item, not yet landed): create/reclaim worktrees with unique branch names and base checks.
3. Turn on `git rerere`: local `rerere.enabled=true`, reusing resolutions of repeated conflicts.
4. Add PR pre-check workflow: `git merge-tree --write-tree origin/main HEAD`, conflicts go red directly.
5. Forbid direct push to `main` in branch protection (gate: `scripts/gitflow.py`).

Acceptance:

- Two agents open worktrees from `main` at the same time, no interference.
- An agent switching branch is rejected by the script (one worktree only one branch).
- A conflicting PR is caught by the pre-check before entering the queue.

### Second cut (3–5 days)

1. Implement the minimal `trit-claim` (local file lock + JSON; single machine first).
2. Wire claim validation into the agent's write tools (`write_file` / patch / shell write).
3. CI adds a "PR changed-path overlap" check: comment/block when two open PRs touch the same path beyond a threshold.
4. Enable GitHub merge queue, or write a serial merge bot.

Acceptance:

- Two agents claim the same file at once, the second fails and shows the holder.
- After claim expiry it can be grabbed automatically.
- Three PRs enter the queue together, `main` stays all green after merging, no "green then red".

### Third cut (1-week pilot)

- Pick the `trit` repo, 3 agents, 3 real tasks as a pilot.
- Record: conflicting PR count, average rebase time, queue wait, claim false-rejection rate.
- Weekly retrospective; too many false rejections relax globs, too many conflicts tighten claim granularity.

### Fourth cut (as needed)

- Multi-machine claim service: small HTTP + SQLite, intranet only, Bearer/TLS by reverse proxy.
- JSON/TOML structured merge driver: merge by key, conflicts output as structured objects rather than text conflict markers.
- `trit-vcs` pilot: only use its claim/audit event format, not connected to the main repo; not the default VCS.

---

## 4. Relation to `trit-vcs`

`trit-vcs` already has a few right things:

- Pre-write claim gate, three-state verdict, unclaimed defaults to reject.
- Hash-chained event log, ref moves auditable.
- Structured conflict objects: a 300-line single-point contention is 381 B, vs 7,780 B for both full texts.
- Git import/export preserves multi-parent graphs.

But it cannot be the mainline now:

- `publish = false`, explicitly not part of the stable API.
- Positioned as "a candidate to replace Git", not a Git compatibility layer.
- Network v0 plaintext HTTP, no TLS, multiple bearer tokens, no multi-tenancy.
- Git bridge does not preserve submodules, signature trust, annotated tag messages.
- `docs/engineering/VCS-BRANCH-ISSUES.md` already records `pull` not moving HEAD, worktree branch occupation, etc. Among them "ref has no CAS"
  was changed to a measured conclusion after A458 source survey: there is a state lock for serialization + a `publish`-layer fast-forward gate; what is missing is branch-dimension authorization
  (any valid token can write any branch), see that doc §2.1, §3.2.

**Conclusion:** treat `trit-vcs` as a lab for "claim + audit + structured conflict"; the mainline stays on Git. Once its branch authorization, TLS, and Git bridge fidelity pass acceptance, then discuss switching one thread over.

---

## 5. If compiler artifacts are a database: how to keep Git conflict-free

This is another thread, but directly related to low conflict.

**Avoid** committing compiler artifacts as one big SQLite/custom DB file into Git. Binary database conflicts cannot be merged, only forcing you to pick a side.

To do it this way:

1. Split compiler output into **content-addressed objects**: one semantic node per file, filename = stable ID / content hash.
2. Additionally output a **text manifest**: stable sort, one object reference per line; manifest conflicts can use union/structured merge.
3. The local database is only an **index/cache**: fully rebuildable from objects + manifest; the DB file goes into `.gitignore`.
4. Objects carry stable IDs, not drifting with line numbers; rename/move edits only the manifest, not object content.
5. CI adds a gate "rebuild DB from objects, then compare behavior"; rebuild failure means not passed.

Thus Git merges "object files + manifest", not database pages; the conflict surface drops from "whole binary DB" to "a few manifest lines". This is also the real reason Blood's AST-in-DB achieves low conflict: not because it uses SQLite, but because **the merge unit becomes content-addressed AST nodes**.

---

## 6. Metrics

During the pilot look only at five numbers, not feelings:

| Metric | Definition | Target |
|---|---|---|
| Conflicting PR rate | PRs with textual conflicts / total PRs | < 10%, aim < 5% |
| Average rebase time | From PR opened to queueable | < 5 min |
| Queue wait | From queue entry to merge | < 30 min |
| Claim false-rejection rate | Rejected by claim but actually non-overlapping | < 10% |
| main red count | Required checks fail after merge | 0 |

At the end of each pilot write a one-page retrospective: which rule did not take effect, which file collides easiest, whether to change layout or claim granularity next.

---

## 7. What we do not do

- No general AST semantic merger (no stable AST/format yet; it would be overturned by format changes anyway).
- Do not use `merge=union` for source code.
- Do not let multiple agents share one worktree.
- Do not merge `Cargo.lock`, generated files, or DB files as hand-written.
- Do not connect `trit-vcs` directly to `main`.
- Do not expect "pull before push" to solve conflicts; it only reduces stale base, not concurrent writes to the same block.
- Do not switch to a VCS with no ecosystem, no CI, no GitHub just because "Git conflicts are annoying"; calculate migration cost first.

---

## 8. Decision table

| Option | Git compatible | Solves | Cost | Conclusion |
|---|---|---|---|---|
| Git + worktree + claim + merge queue | fully | concurrent writes, stale base, serial merges | scripts/discipline/CI | **mainline, do first** |
| Jujutsu (jj) as Git frontend | fully (Git-backed) | automatic rebase, no staging area, conflicts as first-class, workspace isolation | new tool, learning cost | **optional pilot**, not mandatory for all |
| `trit-vcs` main repo | incompatible | claims, audit, structured conflicts | ecosystem/network/TLS/stability | **R&D sidecar**, not mainline |
| AST-in-DB semantic merge | needs building | true semantic conflicts | huge format/tool/migration cost | **long-term**, objectify artifacts first |

**My suggestion:** do the first three cuts in §3 first to bring the conflict rate down within two weeks; meanwhile pilot `jj` in a small repo to verify whether "automatic rebase + conflict objects" is less work than a home-grown queue. `trit-vcs` stays a lab and does not take mainline attention.

---

## 9. First-week checklist

- [ ] `docs/engineering/GIT-LOW-CONFLICT.md` finalized (rules, naming, claim protocol, queue) - [ ] worktree helper script (planned item, not yet landed): create/reclaim/base check
- [ ] PR pre-check workflow: `git merge-tree --write-tree`
- [ ] branch protection: forbid direct push to `main`
- [ ] `git rerere` enabled by default (local + docs)
- [ ] `trit-claim` CLI skeleton (single-machine file-lock version)
- [ ] CI overlap check: warn when two open PRs change the same path
- [ ] Pick 3 pilot tasks, record baseline conflict rate

---

## 10. Compiler-backend view: the Git / DB boundary

Conclusion first: **neither Git nor the database should enter the codegen hot path.**
The backend stays a pure function: `输入 → 输出`. Git goes in `SourceProvider`, the database in `BuildStore / Index`; both are only boundary adapters.

Calling Git / writing DB directly inside the backend breaks four things at once:

- Reproducibility: the same input builds differently in a clean repo and a dirty repo.
- Parallelism: a global lock / single writer jams parallel compilation.
- Testability: hidden state makes unit tests depend on the last build.
- Offline: cannot build without network or Git credentials.

### 10.1 Where Git goes

```text
SourceProvider：Git / 目录 / tar / 自己的 VCS → SourceSnapshot
ArtifactSink：backend 产物 → 本地 FS / CAS / Git manifest / DB index
```

`SourceSnapshot` carries at least:

```text
commit_sha
dirty: bool
working_tree_hash   // 脏工作区按内容算，不只看 commit
submodule_hashes
```

`BuildKey` carries `commit_sha + dirty_hash`: clean repo same commit same key; dirty worktree hashed by actual content, no false hits; caches from multiple agents' worktrees do not cross.

Our own Git (`trit-vcs`) suits being an artifact store / claim store:

- Content-addressed objects, object ID is the content hash, naturally suited to artifact dedup.
- Pre-write claims can claim by compilation unit/path, preventing two agents from compiling the same block.
- Hash-chain audit can record "which commit, which flags, which toolchain, produced what".
- Partial fetch suits large artifact repos, no full sync.

But it is not suitable to take over the source mainline: `publish=false`, not Git-compatible, network v0 without TLS, Git bridge does not preserve submodule/signature/annotated tag.
**Conclusion:** our own Git only serves as an optional backend for `ArtifactSink / ClaimStore`, not taking over the Git mainline.

### 10.2 Where the database goes

Two roles, kept separate:

| Role | Purpose | Recommendation | Risk |
|---|---|---|---|
| Build DB / query cache | `key → artifact`, dependency graph, diagnostic cache, build history | SQLite | schema/GC/invalidation |
| IR / AST database | semantic merge, cross-file queries, IDE | wait until IR stabilizes | schema drift, locks, migration |
| Three-valued analysis DB | three-valued facts, obligations, evidence, tritvec | `trit-db` side path | single writer, M0/M1 maturity |

- **Build DB uses SQLite, not `trit-db`**: SQLite has mature WAL, crash recovery, cross-process reads; `trit-db` is an M0/M1 skeleton, single writer, no MVCC/optimizer/cross-process lock, suited to traces/analysis, not the build-cache critical path.
- **AST/IR database not yet**: IR schema changes fast with the compiler; migration, version compatibility, corruption recovery are expensive; wait for stable node IDs and canonical serialization.
- **`trit-db` for three-valued analysis/audit**: `True / Unknown / False` analysis facts, obligations, evidence, three-valued vector index — that is its unique place, not codegen's build cache.

### 10.3 Pros/cons summary

| Approach | Gains | Loses | Recommendation |
|---|---|---|---|
| Git in backend | easy access to commit | hermetic, parallelism, offline, testability | do not |
| Git as SourceProvider | version/branch isolation, provenance | must handle dirty/submodule/LFS | do, boundary layer |
| Git as artifact store | content addressing, audit | poor binary efficiency, object bloat | use CAS, Git stores only manifest |
| SQLite as build DB | incremental, dep graph, diagnostic cache | must manage schema/GC/invalidation | **do first** |
| `trit-db` as build DB | three-valued/columnar/pgwire | single writer, no MVCC, M0 maturity | not on critical path |
| `trit-db` as analysis DB | three-valued facts, obligations, evidence | ops/migration cost | optional, side path |
| AST/IR in DB | semantic merge, queries | schema drift, locks, migration | long-term |
| Own Git takes over mainline | full control, claims, audit | ecosystem/TLS/stability | R&D/sidecar only |
| DB as single source of truth | strong queries | Git cannot diff, corruption hard to rescue | do not |

### 10.4 Direct conclusions for `trit-build`

`trit-build` already has `build.json`, `cache_key`, and `.trit-cache/<key>.json`; the direction is right. What needs adding:

1. Replace `hash64` (FNV-1a 64) with BLAKE3/SHA-256 for artifact IDs; keep FNV only for fast local checks.
2. Cache key adds toolchain binary hash, target, dependency artifact hash, environment allowlist.
3. `build.json` uses relative paths, stable ordering, schema version, provenance (commit/dirty/toolchain/target).
4. Add a `BuildStore` trait: `LocalFs → SqliteIndex → CasStore`; backend does not directly depend on Git/SQLite/trit-db.

---

## 11. How to shrink build storage

Build storage is not just "compress files smaller"; ordered by return from high to low:

| Means | Saves | Cost | Priority |
|---|---|---|---|
| Content-addressed dedup | same artifact stored once | maintain a blob index | P0 |
| Cold cache compression | text artifacts compress 50–80% | decompression CPU | P1 |
| Unreferenced blob GC | old build leftovers | must guarantee manifest reachability | P1 |
| Semantic cache | store only `truth.tritbin`, regenerate CSV/C | must be able to replay lowering | P2 |
| Hard links/CoW | outputs and cache share blocks | output rewrite pollutes cache | P2 |
| Distributed CAS | cross-machine dedup | network/auth/consistency | P3 |

Minimum landed version of `trit-build`:

1. `<out>/.trit-cache/blobs/<hash>` stores content-addressed blobs; same content written once.
2. Text blobs gzip cold-stored; small files where compression is not worth it stored raw.
3. `write_artifact` writes blob first, then materializes from blob to `out/`; manifest records `hash / bytes / stored / encoding`.
4. `cache_hit` materializes from blob when output is missing; tampered output still counts miss and rebuilds.
5. `trit-build --cache stats` outputs logical bytes, stored bytes, dedup/compression savings.
6. `trit-build --cache gc` deletes blobs unreferenced by any manifest.
7. Tests cover: second build hits, restore from blob after deleting artifact, tampered artifact still misses, GC does not delete reachable blobs.

This is not "saving a bit of disk", but turning build storage into a **deduplicable, compressible, reclaimable, rebuildable** CAS; when connecting our own Git or remote CAS later, the manifest does not change.

**First version landed 2026-11-29**: `crates/trit-build/src/store.rs` does content-addressed blobs + gzip cold storage; `--cache stats` / `--cache gc` are runnable; **by default only `expr.txt` + `truth.tritbin` + `build.json` (lean) are written**, `--full` restores CSV/lookup/direct/design.v, `--compact` kept as explicit lean, derived surfaces regenerated by `--decode`. 10-variable measurement: full 2.07 MiB → lean 12.7 KiB (0.60%); cache layer logical 2.16 MB → actual 218 KB. Added `--cache prune --cache-keep 64`: keep only the most recent 64 manifests by mtime, then reclaim unreferenced blobs, solving old manifests pinning blobs forever; `gc` behavior unchanged. The cargo layer also trimmed the SAT and `clap` terminal chain: `trit-circuit` dependency tree 53 → 20 (including root package), `trit-build` 50 → 39 without `varisat` / `anstream`; added `profile.lean`, single-package isolated target down from 211.8 MiB to 114.9 MiB; stale root `target` 963.7 MiB and 31.2 GB orphan worktree targets cleaned, `E:` free back to 78.2 GiB. Details and recompute commands in `docs/reference/TERNARY-TOOLCHAIN.md` §14 / §14.1.

**Second round same day**: `--no-cache` one-off build does not create `.trit-cache`; `--cache top --cache-top N` lists largest blobs by `stored` bytes; `--cache-prune-after` prunes by `--cache-keep` after a successful build (off by default); `--cache-max-bytes M` compresses the budget within the keep limit by "newest manifest first + unique blob stored bytes"; `.tri`'s `--expect` / `--output` normalized out of the cache key; `--verify-c` and `--verify-hdl` split out of the cache key, and on hit rerun the matching verification (HDL rebuilds tb/mem from `truth.tritbin` and runs iverilog); `wt_target.py` adds `--cache-report` / `--prune-caches` inspection. sccache's `SCCACHE_BASEDIRS` fills in 9 worktree source roots, but re-test is still mainly blocked by `multiple input files` / `incremental` / `crate-type (bin)`, no claim of hit-rate improvement. Public CI has no persistent `out/`, does not run real prune; `.github/workflows/ci.yml` adds an unconditional `wt_target --self-test` gate covering prune argument assembly and the missing-binary branch; `--cache-prune-after` / `--cache prune` / `wt_target --prune-caches` remain explicit CI/inspection entries, not stuffed into the default path of normal builds.

Final review: 2026-11-29. This document is a plan, not an implementation; after each item lands, change its status to "implemented/not done", not just the date (status convention in `docs/positioning/STATUS.md` §1).