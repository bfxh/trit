# Auto-update and one-click update (task draft)

Status: **step two is implemented** (`--check` + `--apply`; ledger entry A415). `--apply` runs precheck → **judge first, land later**
(quarantine copy + judge picks the pre-update tree) → fast-forward → dependency fetch → report; a red gate auto-rolls back by default.
Ledgers are untouched by default (only `--refresh-ledgers` tightens baselines after landing, and it only reports without committing); no commit/push/merge. The upstream half (what evidence to look at when merging) is in §4; readings and merge decisions are in `scripts/gitflow.py`, and the criteria themselves are in `scripts/merge_gate.py`.
Goal: one command to align the main repo's toolchain, dependencies, generated ledgers, and gate state with the latest, with evidence that can be rolled back.

## 1. Why this is needed

- Multiple worktrees / multiple parallel sessions are the norm; manual `git pull` + `cargo update` + regenerating ledgers easily misses items.
- Ledgers (`module_budget` / `test_surface` / `mutants`) and dependency locks are tighten-only ratchets; a missed update turns the gate red on someone else's PR. (Gate: `scripts/module_budget.py`)
- Cross-repo updates (`trit-vcs`, `repo-tools`) have no unified entry point.

## 2. The boundary of one command (`scripts/self_update.py` draft)

```text
python scripts/self_update.py [--check|--apply] [--offline] [--base main] [--keep-on-red]
                      [--allow-payload-cargo-config] [--refresh-ledgers] [--deps-report|--no-deps-report]
                      [--allow-payload-build] [--payload-build check|clippy|nextest] [--allow-ledger-drop]
                      [--no-history] [--align-preview] [--preview] [--no-lean]
```

| Step | What it does | On failure |
|---|---|---|
| 1 Precheck | Worktree must be clean; current branch can fast-forward with upstream; not detached HEAD | Refuse without changing any file; gate: `scripts/self_update.py` || 2 Sync | `git fetch origin <base>` (`--offline` skips); classify up-to-date / fast-forwardable / ahead / diverged | Diverged ⇒ rc1 with zero changes |
| 3 Quarantine trial | `--apply` and fast-forwardable: materialize the new tree **outside the repo** with `git archive`, mirror the pre-update tree's `scripts/` into it, then run gates | Red ⇒ main checkout stays untouched, payload code was never executed |
| 4 Land | Only a green trial runs `git merge --ff-only origin/<base>`; after landing verify HEAD == the SHA just judged | Mismatch ⇒ judge red and roll back by default |
| 5 Dependencies | When `Cargo.lock` exists run `cargo fetch --locked` (`--offline` skips) | Red ⇒ auto-rollback by default |
| 5a Lean gate | When the payload touches the proof domain (`.github/lean-scope.txt`), run `lake build` after landing plus whichever of `lean_axioms.py` / `lean_align.py` / `wsp_lean_align.py` exist; when it only touches the **unproven surface** (`.github/lean-pending.txt`) run the narrow gate: `wsp_lean_align.py` + build only `TritFormal.WspVectors`; `--no-lean` explicitly skips it (recorded in the ledger) | Red ⇒ auto-rollback by default |
| 5b Ledger refresh | `--refresh-ledgers` (off by default): after landing run `module_budget.py --update` and `test_surface.py --update` to tighten the ratchets | Any rc≠0 ⇒ first remove the baselines this command wrote by path, then roll back by default |
| 5c Dependency report | `--deps-report` (on by default, `--no-deps-report` turns it off): when `Cargo.lock` exists and not `--offline`, run `cargo update --dry-run` to report what would upgrade | The report is not a gate: failure to start / offline / no lock just records "no reading this round", never judges red, never writes the lock |
| 6 Report | Old SHA → new SHA, quarantine trial readings, gate results, ledger refresh readings, rollback command | — |

- `--check` only runs precheck + fetch + trial on the current checkout, without landing; `--apply` judges first then lands + dependency fetch, ledgers untouched by default.
- **`--preview` (only with `--check`)**: when fast-forwardable, `git archive` the new tree to a copy outside the repo and run the same gates with the **current judge's**
  scripts, returning "preview green / preview red: which gates". So a scheduled `--check` doesn't just report "there is an update", it also reports
  "does this update pass the gates". Zero writes to the repo (copy lands in `trit-audit`, deleted right after use); Lean gate and build gate still run only after
  landing (they need to execute payload code). Diverged / up-to-date ⇒ state plainly "nothing to preview (not green)".
- No auto-commit, auto-push, or auto-merge by default; "one-click update" means **worktree and gates**, not making release decisions for the user.
- A dirty worktree is always refused (same "dirty means refuse" stance as `trit-vcs pull`). (Gate: `scripts/self_update.py`)
- **The judge does not take the payload**: `scripts/*.py` just fast-forwarded in are judged data. The gate list is chosen by whether the script exists in the judge's tree,
  and before running, the copy's script is verified byte-for-byte against the judge's; new gates that appear only in the payload are recorded as "unjudged" and not executed.
- **A red gate auto-rolls back by default** (`git reset --hard <旧 SHA>`); `--keep-on-red` only prints the command and keeps the scene.
  If extra changes appear in the main checkout after the update, **refuse** auto-rollback — they may not be from this update.
- **The quarantine copy goes under a short root** (Windows): default `<系统盘>:\trit-audit`, overridable by `TRIT_AUDIT_ROOT`, falling back to
  `%TEMP%` only if it cannot be created. `%TEMP%` is often under the user directory (long paths when the username is long), and nesting the copy root under
  `quarantine/crates/<crate>/tests/...` can hit the 260-character limit, making `cargo fmt --check` report
  `os error 206（文件名或扩展名太长）` — that is a **path red**, not a code red (measured 2026-12-03: the same tree
  run with the same command from a short-path checkout is green).
- **`--refresh-ledgers` moves the line "payload code is not executed this time" one step later**, so it is off by default and only takes effect with `--apply`:
  it runs the **post-landing** tree's `module_budget.py` / `test_surface.py`, i.e. the code just fast-forwarded in.
  The rationale is that after landing, the current tree's `scripts` are by definition the next update's judge — the same batch of code will run on your machine
  sooner or later; this only moves ledger tightening from manual to the moment of landing; a successful refresh still only reports without committing, leaving the baseline diff for human review.
  When the refresh judges red, first remove the half-written ledgers this command wrote by path (only those two baseline files): tracked ones restored with `checkout`,
  untracked ones deleted — without clearing them the auto-rollback wouldn't even be reached (the dirty guard treats the half-written baselines as "someone else's manual work" and refuses to roll back,
  leaving an unrollbackable tree). With `--keep-on-red` it is the opposite: the half-written baselines stay together with the scene for investigation.
- **The fmt gate runs per package, but its coverage must equal `cargo fmt --all`**: root workspace members use `cargo fmt -p <包>`;
  **path dependencies outside the workspace** (like `third_party/` excluded via `exclude`) use `cargo fmt --manifest-path <清单>`.
  `--all` formats all members of those packages' own workspaces too (including ones unreachable from the root), while
  `cargo metadata --no-deps`'s `packages` lists only root members, and `cargo fmt -p <非成员>` directly reports
  `not a member of the workspace` — iterating only root members gives **local green, CI red on `cargo fmt --all -- --check`**.
  The plan walks outward along `dependencies[].path` layer by layer (dev / build / optional / target-specific path dependencies are all included);
  `cargo metadata` unreadable, output undecodable, empty plan ⇒ always judge red (an empty set is not green). (Gate: `scripts/self_update.py`)
- **The payload ledger surface is judged separately**: the three ratchet ledgers (`scripts/module_budget_baseline.json`,
  `scripts/test_surface_baseline.json`, `scripts/docs_hygiene_baseline.json`) are compared entry by entry against the pre-update state via git objects;
  **looser** (raised line caps / raised budget lines / lowered test counts / lowered CHANGELOG byte floors / raised drive-path caps,
  including keys newly added by the payload) ⇒ name the specific entries and **refuse to land**, with no bypass flag; ledger deleted, newly added by payload, or JSON/structure unreadable
  ⇒ treat as worst case. Why this surface must be judged separately: when trialing the copy the judge's `scripts/` is overlaid wholesale into it,
  **the payload's own ledgers don't exist in the copy at all**, and the gates read the judge's ledgers — so a payload raising caps is completely invisible during the trial.
  `--check` only reports without judging red (a reading is not a gate), and likewise only reads git objects, never writes the worktree. (Gate: `scripts/self_update.py`)
- **Append-only ledger surface**: `scripts/mutants/*.json` (by `name`) and `.agent/checks/registry.json` (by `id`)
  are likewise compared entry by entry via git objects. **An entry is deleted while the code it covers is still in the payload** (the mutant entry's `file` still exists, the registry entry's
  `scope` still matches existing files) ⇒ name it and refuse to land, only `--allow-ledger-drop` lands; the entry is gone together with the file it covers
  ⇒ legitimate deletion, report count only; an existing entry was modified ⇒ report count only (direction cannot be judged); a deleted entry whose coverage cannot be judged
  ⇒ treat as worst case. **Unreadable manifest shape only reports, never blocks**: if a shape-changing payload were blocked, the judge (pre-update tree)
  could never learn the new shape, and a dirty tree can't change the judge, and changing it turns it into "locally ahead", which would lock up the update path.
- **Payload build gate** (`--allow-payload-build`, off by default): run
  `cargo check --workspace --all-targets` in the quarantine copy (add `--locked` only when the payload carries `Cargo.lock`, add
  `--offline` when `--offline`), red ⇒ do not land, and `--check` judges red too (the copy is outside the repo, the zero-write self-proof is unaffected).
  **This step executes the payload's build.rs and any program it spawns** — exactly what "the judge does not take the payload" was meant to avoid,
  so it must be explicitly allowed; the payload cargo config in the copy is stripped first (if it can't be stripped, don't run and treat as red);
  timeout is `TRIT_BUILD_TIMEOUT_SECS` (default 1800 seconds), counted as "no conclusion = red".
  **The target directory lands by default in the copy's own scratch directory** (deleted with the copy), not the environment's `CARGO_TARGET_DIR`:
  the local one is shared; two sessions each running a round fight over the same target lock, cargo waits instead of compiling, and the build gate silently hangs until timeout
  (the mutation gate hit this for real on 2026-11-05). For speed, `TRIT_BUILD_TARGET_DIR` can point to a shared directory; the receipt will then say
  "may wait for lock". (Gate: `scripts/self_update.py`)
- **Cargo config in the copy's ancestor directories** only reports, never blocks: cargo looks upward from cwd for `.cargo/config{,.toml}`;
  if such a file exists in an ancestor of the copy (local environment, not payload), the build gate reads it — named in the receipt, not judged red.
- **Lean gate** (on by default; `--no-lean` turns it off and records that in the update ledger): the scope list has only one place —
  `.github/lean-scope.txt`, both CI's lean job and `self_update` read it via `scripts/lean_scope.py`.
  Why it runs **after landing**: `lean_align.py` / `wsp_lean_align.py` both need to `cargo run` payload code,
  running before landing violates "the judge does not take the payload"; `lake build` also executes `#eval` during elaboration. After landing
  this tree is already yours; it is local verification, not endorsing the payload. Red ⇒ default auto-rollback (`--keep-on-red` only keeps the scene).
  No `lake` installed ⇒ red (not run does not equal green): install elan, or explicitly `--no-lean`.
  `TRIT_LAKE_BIN` can specify lake (arguments allowed, for test stubs), timeout is `TRIT_LEAN_TIMEOUT_SECS` (default 1800 seconds).
  When only the **unproven surface** (`.github/lean-pending.txt`) is touched, run the narrow gate: `wsp_lean_align.py` + build only
  `TritFormal.WspVectors`. Why not the full set: those paths have no proofs yet; running the whole package would be passing off other proofs;
  why still run it: if Rust semantics changed and the Lean vectors didn't follow, the gap list would turn from "known" to "unknown".
  The narrow gate likewise treats missing `lake` as red.
  The same gate also runs `lean_axioms.py` after landing (if present): `sorry` / `admit` / `axiom` are always red —
  `lake build` only warns on `sorry` and still exits 0; "it compiles" does not equal "it is proved";
  `native_decide` is ratcheted against `scripts/lean_native_decide_baseline.json` (decrease only; raising needs
  `--update --force` and an explanation in the PR). This gate's baseline is **the payload's own**, so it is not part of the pre-landing trial surface:
  in the trial copy `scripts/` is wholly overlaid by the judge, and judging with the judge's baseline would wrongly kill a legitimate "raise baseline + add native_decide".
- **CI's lean job uses the same list as local**: `lean.yml` does not filter by `paths` on `pull_request`
  (path filtering would make a required check wait forever on unrelated PRs); `lean_scope.py` decides the scope and then whether to run;
  it is already in `.github/required-checks.txt`, so the merge path can no longer skip proofs. There is also a weekly scheduled run on Mondays,
  catching proofs that "rot even with nobody changing them" (toolchain drift / unregistered paths).
- **Single-instance lock** (only `--apply` grabs it): the lock file lives under a stable root **outside the repo** (`<系统盘>:\trit-audit`,
  overridable by `TRIT_AUDIT_ROOT`), file name is a hash of the repo's absolute path (repos don't interfere), content is
  `{pid, host, branch, started, token}`, grabbed via `O_EXCL`. Three decisions are hard-coded:
  someone else is **still alive** (same host and pid exists) ⇒ refuse to land, HEAD untouched, receipt names pid / branch / start time,
  telling the person to wait for it to finish; pid **dead** (stale lock) ⇒ take over and say plainly "old lock pid=… is gone";
  lock **unreadable** or **written by another machine** ⇒ liveness undecidable, treat as worst case and refuse, giving the path for manual cleanup.
  `--check` only **reports** ("this round's reading may interleave with it"), never grabs the lock, never judges red.
  On exit only delete the lock carrying its own token — a mismatched token means the lock was taken over; never touch someone else's lock. (Gate: `scripts/self_update.py`)
- **Update ledger** (only `--apply` writes it, `--no-history` turns it off): **append-only** JSONL named per repo under the same stable root.
  The start line is written **before landing** (time / repo / branch / allow flags passed this time), the
  end line at **wrap-up** (rc / relation / old→new / post-landing HEAD / first 60 lines of receipt).
  Start line unwritable ⇒ **do not land** (this update would have no record; pass `--no-history` explicitly if you must land);
  end line unwritable only reports loudly — landing already happened, no rollback just for bookkeeping.
  The cost is explicit: `--apply` is no longer zero-write from now on (`--check` still is), and the ledger is outside the repo and manually editable,
  the judge never reads it, it is audit-only.
- **Alignment preview on divergence** (`--align-preview`, a reading not a gate): use `git merge-tree --write-tree`
  to compute the `merge(本地, origin)` result tree side-effect-free, materialize it as a copy outside the repo, and run the same gates
  (the judge is still the current tree's `scripts/`); the receipt states plainly **it is judging a hybrid tree of "payload + your local commits", not the pure payload**,
  and gives "all gates green after merge / would be red: <gate names>". On conflict ⇒ **do not run gates**: on conflict `merge-tree` still writes a tree with
  conflict markers and rc=1, a tree full of conflict markers cannot be used as gate readings. Diverged still gives rc=1 — the preview does not merge/rebase for you.
  To preserve `--check`'s zero-write, the merge tree is written into a **temporary object store outside the repo** (`GIT_OBJECT_DIRECTORY` +
  alternates pointing back at the repo object store); the copy is materialized with the same env to read it, and the repo's `count-objects` grows by not a byte.
- **Build gate levels** (`--payload-build check|clippy|nextest`, default `check`):
  `check` = `cargo check --workspace --all-targets`;
  `clippy` = `cargo clippy --workspace --all-targets -- -D warnings`;
  `nextest` = `cargo nextest run --workspace`. Higher levels have a larger execution surface: `nextest` **really runs the payload's
  test code**, so use it only when named explicitly; a level that cannot start (cargo-nextest not installed etc.) counts as red;
  the receipt names the actual command run; a wrong level ⇒ usage error rc2.
- **Receipt encoding**: python gate subprocesses get an extra `PYTHONIOENCODING=utf-8` (on Chinese Windows subprocesses write to the pipe in
  cp936 by default); the judge decodes strictly as utf-8 first, falling back to the local preferred encoding if that fails — judging still uses rc,
  and the receipt no longer has garbled lines.

## 3. Relationship with trit-vcs

- `trit-vcs pull` already does "filtered tree manifest + sparse materialization", but **does not touch the client HEAD and does not delete extra local files** (ledger A344 self-reports this gap).
- The final form of auto-update should reuse `trit-vcs`'s ref/commit semantics: update = fast-forward ref, diverged = explicit refusal, never silently overwrite.
  The A458 survey confirmed the other side is exactly like this (VCS-BRANCH-ISSUES §2.1); this went from an idea to an existing implementation that can be wired up.
- The premise "wait for `trit-vcs` to fill in merge / branch update" no longer holds (A458): `publish` is just fast-forwarding a ref,
  `merge` is a line-level three-way merge that **does not touch HEAD / ref / index** (that doc §2.2). The main-repo side still only does Git fast-forward + gate verification
  (gates judge the quarantine copy, the judge takes the pre-update tree), but the reason is now the other side lacking `pull --update-ref` (that doc §1.1);
  branch-level authorization is already supplied by `bfxh/trit-vcs#87` (`89b1569`) (token lines `allow=/deny=`, see that doc §3.2),
  no longer a gap.

### 3.1 Wiring contract (implemented on the trit-vcs side, not yet wired on the main-repo side)

The object is `bfxh/trit-vcs` (already split out; the main repo keeps only a pointer), the issue list is in `docs/engineering/VCS-BRANCH-ISSUES.md`.
What the main-repo side needs is not a new protocol, just switching the **data source** of the six steps in §2 from `origin/<base>` to trit-vcs's ref,
with not a single judging or rollback semantic changed (gate: `scripts/self_update.py`). Four points:

- **Update = fast-forward ref, no other way**. `branch update <ref名> <提交id>` only writes when the target is a descendant of the current value;
  anything else (diverged, behind, non-ancestor) is refused with a structured reason. On the main-repo side `self_update` keeps judging "diverged" as
  rc1 with zero changes, not degrading into "take the latest snapshot" just because the other side is trit-vcs. The fast-forward gate already exists at the `branch update` / `publish` layer
  (the main repo need not demand CAS again); `bfxh/trit-vcs#87` (`89b1569`) already split non-fast-forward reasons into
  `non_fast_forward_behind` (target behind current) and `non_fast_forward_diverged` (diverged from current),
  HTTP status is still 409, remediation gives the corresponding next step, so the main repo can tell re-run from stop.
  (Gate: precheck/self-test of scripts/self_update.py)
- **Only after the ref is written has the worktree caught up**. `pull --update-ref <branch>`'s acceptance surface is HEAD matching that ref,
  and leftover local files after materialization being named (neither silently kept nor silently deleted). The `self_update` side still refuses any dirty worktree,
  and keeps §2's byte-level zero-write self-proof: both sides must share the same definition of "dirty", otherwise trit-vcs's unmaterialized directories would be
  misjudged by the main repo as someone else's manual work (VCS-BRANCH-ISSUES §2.3 already answered: unmaterialized directories **do not appear at all** in status/diff,
  so the other side reporting "clean" only means clean within the sparse scope — the main repo must treat out-of-scope as unknown, not clean). (Gate: `scripts/self_update.py`)
- **Arbitration of concurrent ref writes is already over there**. Ref writes to the same central directory are serialized by a state lock; all non-fast-forward are refused (HTTP 409);
  cross-machine has Bearer token and actor enters events; the `self_update` side treats 409 / `NonFastForward` as "no update this round"
  rather than "red", provided it really means a collision. `bfxh/trit-vcs#87` (`89b1569`) added two pieces:
  ① **branch-level authorization**: token lines of `serve --token-file` support `allow=p1,p2` / `deny=p1,p2`
  (patterns limited to ASCII alphanumerics and `. _ - * ?`, `*` any length, `?` single char, deny wins; old tokens without these two fields
  keep being writable for any ref). A refused publish returns 403 `ref_forbidden` and records a `deny` audit event, without writing the ref.
  ② **reason code split**: `branch update` / `publish` / `pull` non-fast-forward split into `non_fast_forward_behind` and
  `non_fast_forward_diverged` (HTTP still 409, remediation separate). The main-repo side has not yet wired `--source vcs`,
  still reads `origin/<base>`; before wiring, `self_update` keeps using the existing precheck logic.
- **The judge is still in the main repo**. Having trit-vcs materialize the payload does not change the judge-first-then-land boundary: gate scripts still take the **pre-update** tree,
  and the materialized result is treated as judged data first. New surfaces brought by cross-repo (trit-vcs's own `scripts/`, hooks, materialization filters) are handled by the same criterion as §2's
  cargo config — new executable/source-fetching surfaces ⇒ name them and refuse to land unless an explicit flag allows it.

The three questions that had to be answered before implementation (all on the trit-vcs side, main repo untouched) are now answered (A458, `VCS-BRANCH-ISSUES` §2):
the CAS cell **is not needed** (state lock + fast-forward gate already exist, reason codes also filled in); divergence detection **is really done** (`merge_base` walks the full parent graph);
unmaterialized directories **do not appear at all** in status/diff (so the dirty definition is filled in by the main repo). The other two cells changed the main repo's premise:
deleting a branch leaves a `ref_missing` red on the other side rather than vanishing silently (that doc §3.1); the other side has token auth and per-token ref ACLs,
but no hosted branch protection/approval (that doc §3.2) — gate review stays independent of the other side, don't expect the remote to block for you.
The main-repo wiring is unchanged: adding `--source vcs` to `self_update` only swaps the ref read in precheck step 2,
the other five steps and all flag semantics reuse the existing implementation, and the counter-example fixtures likewise reuse §5's batch.

Landing status (A468 / #87): trit-vcs already landed `branch update` per the first point (`bfxh/trit-vcs#81`, `9938b3f`; #87 added reason codes) —
the target must exist in the store, a missing ref is created, an already-pointing one is a no-op (no event written), it writes only when `merge_base(current, target) == current`,
rollback/divergence/unknown target are all refused (with `non_fast_forward_behind` / `non_fast_forward_diverged` reason codes respectively; an unknown target actually falls into `Store`).
#87 (`89b1569`) also landed token-line `allow=/deny=` branch ACLs and 403 `ref_forbidden`. The main-repo side has not switched its data source yet:
`self_update` still reads `origin/<base>`, `--source vcs` is not done yet; `trit-vcs`'s `pull --update-ref` is also still unimplemented.

## 4. Merge-time evidence gate (`scripts/gitflow.py merge`)

Judge-first-then-land only covers "the moment my machine lands". The upstream half is filled in by the merge chain: `gh pr merge` is constrained only by **branch protection**;
if protection isn't configured or `strict=false`, GitHub won't block for you, and `gh pr checks <分支>` reads "the head as of the moment of reading".
Four criteria (readings and polling in `watch_and_merge`, the criteria themselves in `scripts/merge_gate.py` — only pure functions can be counterexamined one by one):

| Criterion | What it blocks | Where |
|---|---|---|
| Judged SHA == merged SHA | Someone pushes one more commit mid-review ⇒ merging new code with old commit's evidence | `pr_evidence` reads once before and once after; mismatch voids this round and re-reviews |
| Required checks present and actually run | Renaming or deleting a job named in the ledger ⇒ the name is no longer in the list, and bucket readings only see "the rest are green"; adding `if:` to make it skip is the same | `green_audit` + `required_ledger` |
| Server actually blocks | A gate is in the ledger but protection wasn't pushed ⇒ that gate never existed on GitHub's side, merges go through even when red; `strict=false` also lets behind branches through | `protection_evidence` + `protection_problems` |
| Tag signature has a reading | Release anchors should be unforgeable signatures, yet the merge log can't tell | `remote_tag_evidence` + `tag_gate` (report-only by default; blocks only when the server has `required_signatures` on or `--require-signed-tags` is added, see below) |

- **The ledger is taken from the base branch** (`gh api .../required-checks.txt?ref=<base>`), not the copy the PR carries:
  reading the PR's copy would let the code under review define its own requirements — deleting two lines of the ledger removes two gates — same stance as judge-first-then-land.
- Ledger unreadable ⇒ an empty list does not mean no requirements; state plainly "this round judges by bucket only", never silently green. Same for protection rules unreadable (report only, don't block).
  When `baseRefName` is unreadable (gh hiccup, branch mapped to multiple PRs) the whole server half didn't run, and that must be declared too
  (`server_note_src`) — local criteria still run (bucket + ledger presence; head SHA and base were read by the same `gh pr list`, which probably
  vanished too), but "not checked" must not be written as "checked" (gate: `scripts/merge_gate.py`).
- **Protection reconciliation judges the server**: `required_status_checks.contexts ⊇ 台账` and `strict=true`; a missing one is named with a fix
  (`python scripts/gitflow.py branch protect --apply`). This gate may not be fixable on the spot — `branch protect` must first prove those jobs really run on open PRs;
  when a head cannot read the workflow it refuses to push. So a name was left for allowing just this part:
  `--allow-protection-gap` / `ALLOW_PROTECTION_GAP=1`; allowing it prints where the pass came from together with every gap.
- **Protection is self-healed after a successful merge**: after `gitflow merge` lands it reads this squash's `merge_commit_sha`;
  if the change touched `.github/required-checks.txt`, it immediately runs `branch protect --apply` to push the new list to
  the server; if the push fails it judges red and gives a manual command (the PR is already merged by then; what's red is "the server still blocks by the old list").
  If the PR/commit can't be read it only reports without judging red: auto-sync is a backfill, it must not swallow the merge result.
- **When switches are flipped, `branch protect --apply` flips them back**: `allow_force_pushes` / `allow_deletions` /
  `enforce_admins` have exactly one set of safe values (`merge_gate.SAFE_SWITCHES`, criterion and fix from the same source; two copies would eventually drift into "the gate says block,
  the command does nothing"). PUT is a full replacement; if the values of these three switches were carried over from the server as-is ⇒ one flip could stay at a bad value forever.
  Now it only changes them when "the value read is bad", and after changing reads back the whole protection to verify (PUT 200 does not equal effective;
  mismatch judges red and gives a rollback point); unreadable ones are neither touched nor guessed (`switch_audit`'s "unreadable ≠ safe" stays).
  If there is a real reason to keep the current value, add `--keep-server-switches`.
- **Re-read protection before merging**: the waiter runs 30-40 minutes; server facts can't be computed from the moment work started alone (`server_read`'s cache
  only saves gh calls, it is not a promise that "protection won't change"). When about to merge, re-read `.../branches/<base>/protection` and run the same
  `protection_problems`: if caught, void this round, reset the cache and re-review, instead of merging on old readings assuming "the server will block".
  The tag half is not re-run (it costs several `gh api` calls each time), and the `--allow-protection-gap` path isn't re-read either — allowing it is itself
  declaring "I know the server isn't blocking and I still merge".
- **Even a timeout must have readings**: the wait window filling up does not mean "CI failed". Four kinds of stall look alike (all just "not merged"), but remedies differ completely:
  checks still running, server refusing every time, head moved by trunk so each round's evidence is void, auto-sync using up the quota. So
  `watch_and_merge` records `waited`/`tried`/`head_moves`/`syncs_used`/`last_refuse` as it runs, and on timeout prints those four numbers
  plus the required checks named by the last round's `green_audit` — saying only "merge timed out (about 40 minutes)" pushes the judgment back to a human guess.
  The remedy text explicitly says "don't raise the sync quota": extra merge commits move trunk even faster, hiding the livelock deeper.
- **Trunk single-flight**: when `gitflow merge` runs in parallel in the same repo, each pushes merge commits into main ⇒ trunk moves faster than CI,
  and under `strict=true` nobody can merge (A444 measured: all 22 required checks green yet `BLOCKED` for a long time). So before really touching trunk, grab a lock first;
  the lock directory is under `git rev-parse --git-common-dir` — only when multiple worktrees share the same one is it "single-flight". The lock holds only pid and target branch;
  the verdict goes to `merge_gate.merge_lock_verdict`: no lock, or holder process gone ⇒ take over and say it clearly ("took over stale lock");
  **an unreadable pid is always treated as alive**, never guessed dead, left for a human to delete the lock; only `TRIT_MERGE_ALLOW_CONCURRENT=1` allows parallelism. Waiting for the lock uses no sync quota,
  doesn't touch trunk, and the timeout diagnostics gain a "waited for trunk single-flight lock N rounds" reading. Lock age is deliberately not read: judging "hung for an hour" would need reading the wall clock during waiting,
  which the fake clock in self-tests doesn't have — rather than inventing a number, report pid and branch only; alive means wait, dead means take over. (Gate: `scripts/merge_gate.py`)
- **The gate version reports itself first**: the merge chain's criteria live in `scripts/gitflow.py`; whichever directory the script is run from, that copy's gates apply. With multiple worktrees +
  stacked PRs the easiest pitfall isn't CI, it's the queue's `cd` sitting on an old branch: the A444/A446 hardenings are already in main, yet the running merge
  judges "prohibited the merge" from `gh pr merge`'s stale cache; measured that copy was 17 commits behind main. So `merge` at start compares blobs (worktree copy vs `origin/main` copy) and reports:
  same / old by N / new by N / diverged / worktree modified uncommitted; old and diverged additionally name "which already-merged hardenings this copy lacks" (8 self-test cases). It's a reading, not a gate — doesn't block, otherwise stacked-PR debugging would be impossible; if unreadable, say so.
- **Before deleting the head branch, check who uses it as base**: squash merge wrap-up deletes the source branch, and a stacked lower PR's base is exactly that branch —
  GitHub won't retarget them to trunk, so after deletion they become dead records "PR still open, branch gone, content not in main either" (#1074/#1077 measured; both
  had to be manually retargeted to main to be rescued). So `delete_head_branch` first uses `open_base_index` to check who uses it as base:
  someone does ⇒ keep it and name which ones; list unreadable ⇒ keep it too (unreadable ≠ unused); only when confirmed unused send DELETE.
  The fallback `gh pr merge` no longer passes `--delete-branch` either — branch deletion has only this one exit that looks at stacked PRs.
- **"No protection" and "unreadable protection" are two things**: GitHub returns the same 404 for both, so
  `protection_evidence` after a failed GET reads `.../branches/<base>`'s `protected` once more — only `False` means "this branch has not a single rule"
  (`unprotected`), everything else is `unreadable`. Trunk + `unprotected` ⇒ judge red
  (required checks, `strict`, tag signatures, five switches all ineffective; SHA binding can't save it either); a stacked middle branch + `unprotected`
  ⇒ only say "the server doesn't block this round, the red line rests entirely on local gates; the server's guarantee comes at the hop when it merges into trunk". The three states are
  `read`/`unprotected`/`unreadable`; `is_trunk` is determined by `GET /repos/{repo}`'s `default_branch`; if the trunk name can't be read
  leave `None` rather than guessing. The fix command must also really fix: `branch protect --apply` on an unprotected branch takes the `create` path
  to create the rule, with no current values to carry over ⇒ write per `SAFE_SWITCHES` and verify value by value on read-back (previously this path just printed a hint and returned 0).
- **No guessing on the write side either**: PUT is a full replacement; "not sending this key" equals resetting it to GitHub's default (`enforce_admins` off by default,
  `required_signatures` off by default). When `enforce_admins` is unreadable, write the criteria table's safe value (never weaker, and not left unfixable forever just because it's unreadable);
  when `required_signatures` is unreadable and not named ⇒ `unreadable_carried` refuses to write outright;
  either `--require-signed-commits` explicitly enables it, or `--force` to knowingly write the default. (Gate: `scripts/merge_gate.py`)
- **Blocking-proof fetches workflows by the PR's head commit, not by branch name**: a fork PR's branch name doesn't exist in the base repo
  (`?ref=feat/xxx` ⇒ 404); reading by branch name reports "I fetched the wrong ref" as "these jobs don't exist on this head",
  and would then misjudge a gate to be pushed as "setting it would deadlock others". `open_pr_list` therefore reads `headRefOid`,
  `remote_workflow_jobs` fetches by SHA, blocking names carry `分支名@sha8`; only if unreadable fall back to branch name, still judged by "can't prove it ⇒ not allowed to set". (Gate: `scripts/gitflow.py`)
- **Tag signatures are not blocked by default**: the 6 published tags on the remote all read back unsigned (lightweight tags pointing straight at commits,
  no signature block); judging red from the start would be a gate that can never be closed. Upgrading to blocking has only two paths: the server turns on
  `required_signatures` (then it is already an effective requirement), or add `--require-signed-tags`. Even without blocking it must print readings like
  `v0.11.0=未签名(unsigned)` — "not checked" and "checked but not required" must be distinguishable.
  Signature readings always go through `gh api .../git/tags/<sha>`'s `verification`, never local gpg:
  `git log --format=%G?`, `git verify-tag` on this machine spawn gpg-agent stuck on a stale lock and hang.（Gate: `scripts/merge_gate.py`）
- **The upgrade order is "explain history first, then turn on the gate"**; reversing it would turn every merge that day red:
  1. `scripts/release.py` switches `git tag -a` to `git tag -s` — if signing fails (`user.signingkey` not configured,
     `gpg.format=ssh` but the private key file missing, or the signing command hangs) it **refuses**, never silently falling back to `-a`; deliberately leaving an
     unsigned tag needs explicit `--allow-unsigned`, with the cost printed in the output. Tagging goes through `tools/proc_tree.py` + 60-second
     timeout: a hang takes the whole process tree down, leaving neither half a tag nor a core-burning grandchild.
  2. List the historical unsigned tags one by one in `.github/legacy-unsigned-tags.txt` — **read the base branch copy**
     (same "judge doesn't take payload" as `required_ledger`); deleting a line in the PR equals granting yourself an exemption, doesn't count.
  3. `python scripts/gitflow.py branch protect main --require-signed-commits --apply`: writes the server's
     `required_signatures` and **reads back to verify** (PUT 200 doesn't mean effective; if the schema is ignored or token lacks permission,
     judge red with a rollback point). `--require-signed-commits` without `--apply` only reports current state and says plainly nothing was written.
- **An unreadable list must not collapse into one state**: `read` (file exists; empty list = strict, still blocks) / `missing` (really 404 ⇒
  judge red with the fix "list the published unsigned tags one per line") / `unreadable` (gh hiccup, no permission ⇒ report only this round
  and say "this is not green"). Judging the third kind red would stall everyone's merges on one network glitch. If a tag on the list can now verify
  (criterion in `scripts/merge_gate.py`), the gate reminds "this line can be deleted now" — an exemption list rotting in place is also a debt. When `--require-signed-tags` explicitly
  asks to block, it doesn't accept the "unreadable" escape hatch; it judges hard against an empty list.
- **The merge ledger must not just look at both sides**: the mutants manifest and check registry are append-only ledgers that "delete entries and modify entries too";
  porting the ratchet's max/min onto them would resurrect entries the other side deleted. So `scripts/merge_json_union.py` for these two
  shapes uses the common ancestor (`%O`) passed by git for a three-way verdict: mutants by `name`, `checks` by `id`, whole-entry comparison —
  one side untouched takes the other side, both changed to the same takes that value; one deletes while the other modifies, both add the same name differently, duplicate names in the manifest,
  top-level keys changed on both sides — all exit 1 leaving the conflict to git. Line-number lists like `covers` take the union only when both sides merely appended to the ancestor,
  sorted numerically (`L30` before `L204`, not lexicographically). Written key order must be fixed too: fields traversed in the order
  ancestor → ours new → theirs new; traversing a `set` would make two synced rounds on the same branch pair write diffs differing only in key order —
  in self-tests `PYTHONHASHSEED` 2/5/10/11 each spawns a subprocess to re-run and compare bytes. Wiring is in `.gitattributes`
  (`scripts/mutants/*.json`, `.agent/checks/registry.json` use `merge=json-union`); checkouts with the old driver installed must re-run
  `python scripts/hooks.py install` to refresh the stable copy `trit-json-union.py`, otherwise merges still run the old driver that doesn't know these two shapes.
- Real PR reading (#1051, 43 checks): 41 pass + 2 skipping; the two `skipping` ones are exactly the `mutation (full)` series that the ledger's head lists as not settable as
  required ⇒ the new criteria don't hurt everyday merges.
- Real repo reading (2026-12-02, `bfxh/trit:main`): protection contexts already pushed level to the ledger's 22 (20 before pushing; missing
  `security gate (quick, fail-closed)`, `alloc guard (limits enforcement)`; `strict=true` untouched all along);
  before pushing, on 10 trunk PRs both checks were already `pass`, so making them required blocked nobody.
- Real repo reading (2026-12-03 onwards, `bfxh/trit:main`): `required_signatures` **is on** and verified on read-back
  (`提交必须签名：True`). The order is a hard constraint: first get the exemption list and criteria into main (#1053), then fix PUT's
  `required_signatures` shape (#1060, otherwise the whole PUT is rejected with 422), and only then branch protect main --require-signed-commits --apply. Measured after enabling: main's last 4 squash merge commits have verification.verified=true
  (signed by GitHub itself), so merges via PR are unaffected; direct pushes to main were already blocked by `enforce_admins=true`.
  The remote's 6 tags v0.11.0 v0.9.0 v0.8.2 v0.8.1 v0.8.0 archive/orchestration-core-2026-11-03 are historically unsigned ⇒ accounted for one by one by .github/legacy-unsigned-tags.txt,
  no published ref needs rewriting. (Gate: `scripts/gitflow.py`)
- Real repo reading (2026-12-03, `bfxh/trit`): with the signature gate on, #1064 merged into main via squash (`000f8d74`),
  `gh api repos/bfxh/trit/commits/000f8d74 --jq .commit.verification` returned `verified=true / reason=valid`
  — the first sample taken **after the switch was turned on**; the 4 earlier ones were looking back at history. The merge chain path has not been blocked by the signature gate so far.
- Two gh field pitfalls (measured 2026-12-03; A435's first round fell on exactly these two, and the registered criteria never fired once):
  in `gh pr checks <n> --json bucket` the "cancelled" bucket name is **`cancel`**, not the check-run conclusion's
  `cancelled`; and gh has **no `timed_out` bucket** — timeouts fold into `fail` in its counts. Another one: run-level
  `conclusion` can be `failure` while the red job inside is `cancelled` (run `46957753916`, PR #1057),
  so picking what to re-run must not rely on the run list's conclusion, only on the run id in that red check's own `link`, then
  `gh run view --json headSha` to confirm it is this round's.
- SHA-bound server-side merge (measured in the same round): #1064 with all 22 required checks `success`, branch containing all of main,
  no ruleset, nothing pending review, `gh pr merge` kept reporting "base branch policy prohibits the merge" until the wait window
  ran out; the same PR switched to gh api -X PUT repos/bfxh/trit/pulls/1064/merge -f merge_method=squash -f sha=<head> succeeded immediately. gh's precheck reads GitHub's asynchronously computed mergeable_state, which lags when trunk
  just moved, so "already allowed" gets described as "policy blocked". The tool now prefers the SHA-bound path (which also hands "judged SHA == merged SHA"
  to the server to judge itself), and dispatches on `mergeable_state`, no longer taking that sentence as "wait a bit more".
- Branch protection reconciliation (`ci_integrity.py`, `gitflow protect`) governs "GitHub-side requirements match the workflows";
  these criteria govern "at the moment I press merge, is the green commit the one I'm merging, and does GitHub really block". Two things, both needed.

## 5. Acceptance criteria (fill in readings at implementation)

- Clean worktree: `--check` leaves `git status --porcelain` identical before and after (writes no file).
- Dirty worktree: rc=1, zero changes.
- Fast-forward failure / diverged: rc=1, output old SHA, new SHA, and the divergence point.
- Offline: `--offline` runs local gates only, no network access.
- Under the same SHA, `self_update`'s gate results match running each one by hand.
- Judge first then land: at the moment of judging the main checkout is still the old SHA; gate scripts carried by the payload are not executed even if broken (marker-file counter-proof).
- Payload-carried `.cargo/config{,.toml}`: strip it before running gates in the trial copy; before landing compare blobs, **new or modified** and carrying
  execute/source-fetch keys (`build.rustc-wrapper`, `target.*.runner`, `env.RUSTC*`, `alias.*`, `source.*`,
  `registries.*`, `patch.*`, `net.git-fetch-with-cli`) ⇒ name the file and key and refuse to land.
  Only `--allow-payload-cargo-config` lands, receipt records "not isolated".
- Red gate: rc=1, HEAD untouched, no payload files came in; failure after landing rolls back by default, and refuses to roll back if the worktree became dirty again.
- Payload ledgers: `--check` names regressed entries but still rc0 (a reading is not a gate); `--apply` rc1, HEAD untouched;
  ledger deleted / unreadable JSON / unreadable shape likewise refused; all three tightened (net change stricter) ⇒ lands as usual.
- fmt coverage: in a nested-workspace fixture (root workspace `exclude`s `third/`, `third/` has 3 members of its own,
  one unreachable from root), the plan = root members + all members of path-dependency workspaces; packages outside the workspace go via
  `--manifest-path`; break the unreachable-from-root package ⇒ the per-package gate and `cargo fmt --all -- --check` go red together;
  `cargo metadata` unreadable ⇒ fail-closed.
- Append-only ledgers: `--check` names deleted entries but still rc0; `--apply` deleting an entry that "still covers existing code" ⇒ rc1, HEAD untouched;
  `--allow-ledger-drop` ⇒ lands and still names it in the receipt; entry deleted together with the files it covers ⇒ report only and land;
  deleted entry whose coverage can't be judged ⇒ worst case; whole manifest deleted ⇒ name every entry; unreadable shape ⇒ report only, don't block;
  appended entries ⇒ land as usual.
- Payload build gate: without the flag ⇒ no build gate, a payload that doesn't compile still lands (off by default); with the flag ⇒ build gate red, doesn't land;
  `--check` with the flag likewise judges red with zero writes; payload compiles ⇒ green and lands; only test targets fail to compile ⇒ `--all-targets`
  makes it red; payload carries a `.cargo/config.toml` that trips compilation ⇒ build gate strips it first, still green (the config surface is judged
  separately by the pre-landing step); cargo config in a copy ancestor directory is named; timeout (push `TRIT_BUILD_TIMEOUT_SECS` down to 0.01 seconds)
  ⇒ rc1 and names "no conclusion, treated as red", process tree taken down together (`subprocess.run(timeout=)` only kills the direct child,
  rustc grandchildren keep burning cores).
- Lean gate (real fixture): payload only changes `README.md` ⇒ states "proof domain untouched", doesn't run, rc0;
  payload changes `lean/**` ⇒ after landing runs `lake build` + whichever align scripts exist (`TRIT_LAKE_BIN` points at a stub),
  receipt has `门 Lean lake build: 绿`; stub judges red ⇒ rc1 and default rollback to old SHA;
  `--no-lean` ⇒ explicitly writes "not proved, not green" and still lands (update ledger start line carries `--no-lean`).
- Single-instance lock: another session alive ⇒ rc1, HEAD untouched, lock file untouched; pid dead ⇒ take over (named in receipt) and land as usual,
  lock deleted after use; unreadable lock / written by another machine ⇒ worst case refuse with path; `--check` only reports, rc unchanged,
  doesn't grab the lock, doesn't write the ledger.
- Update ledger: one `--apply` appends start/end two lines outside the repo (no ledger file in the repo); end line carries
  rc / old→new / post-landing HEAD / gate receipt; start line carries branch and allow flags passed this time; `--no-history` lands as usual
  with row count unchanged; start line unwritable (ledger path occupied by a directory) ⇒ doesn't land, HEAD untouched, lock also released.
- Alignment preview: no flag ⇒ refusal only, no preview; local-side red is visible (merge tree includes local commits), payload-side red is also
  visible; both sides change the same spot ⇒ reports conflict and **does not run gates**; all gates green after merge ⇒ states all green but diverged still rc1 (preview is not a gate);
  before and after preview the repo's `count-objects`, HEAD, `git status` all untouched (merge tree written into a temp object store outside the repo).
- Build gate levels: `build_cmd`'s three levels assembled verbatim correctly (clippy with `-D warnings`, nextest really runs tests);
  on a real fixture `--payload-build clippy` / `nextest` both green and receipt names the actual command;
  wrong level ⇒ rc2 and not a single gate runs.
- Receipt encoding: python gate subprocesses carry `PYTHONIOENCODING=utf-8` (the receipt can read that it was set); undecodable bytes
  don't crash the stack, fall back to local preferred encoding; non-utf-8 bytes decode back via local preferred encoding (Chinese receipts no longer garbled).
- Trial surface matches CI: a gate script named by CI is in neither `GATE_SCRIPTS` nor `GATE_EXEMPT` ⇒ judge red and name that gate;
  an exemption entry without a reason ⇒ judge red (the exemption list must not become an inspection-free channel); mentioned in a workflow only in a **whole-line comment** ⇒ not counted as named;
  `.github/workflows` exists but not a single `scripts/*.py` can be read ⇒ judge red (unreadable list ≠ no gates in this repo);
  really no workflows directory ⇒ states "skipped, not green" (neither red nor pretending green); exemption entries CI no longer names ⇒ report count only.
  The wiring assertion requires this red to come out of `run_gates`' return value, not just the function itself judging red.
- The hard condition for expanding the trial surface is "runs with zero arguments, runs offline, read-only, still judges in a quarantine copy **without `.git`**":
  `privacy_scan.py` run bare needs `.git` (`git ls-files` for the public surface); a copy without `.git` measured rc1
  "privacy: 需要在 git 仓库里跑" ⇒ it goes on the exemption list, not the trial surface.

`--apply` measured (self-test 163/163, local, 2026-12-11; Lean gate 4 cases + `--preview` 3 at the end):

- Fast-forwardable: judge first then land ⇒ HEAD becomes `origin/main`, new files in place, report `git reset --hard <旧 SHA>`.
- Already up to date: rc=0, no action; dirty tree / diverged / detached: rc=1, zero changes.
- `--offline`: no fetch, no `cargo fetch`.
- Payload plants a mine in `scripts/docs_hygiene.py` (execution writes a marker file): gate reading comes from the judge script
  (`judge ran`), marker file absent (payload script was never executed), and at judging time the main checkout is still the old SHA.
- Red gate (a `bad.txt` in the copy triggers judge red): rc1, HEAD untouched, no payload files came in.
- Rollback three states: `--keep-on-red` only gives the command; by default auto-rolls back to old SHA; other changes appearing after the update ⇒ refuse rollback.
- Quarantine copy can't be created (bad ref) ⇒ fail-closed, doesn't land; deleted right after use, `git worktree list` still 1 entry.
- `--refresh-ledgers` (ledger gates use stubs: gate mode quietly green, `--update` writes/refuses, otherwise the trial-copy step itself goes red and
  the post-landing half can't be tested): both gates green ⇒ rc0, both baselines stay in the worktree as untracked new files, report "2 baseline changes",
  HEAD == `origin/main` with no extra commits; without the flag ⇒ not a single refresh reading; re-running with uncommitted baselines ⇒ still dirty tree refuses update.
- Refresh red (`test_surface.py --update` prints REFUSED rc1): rc1, `已自动回滚到 <旧 SHA>`, no half-written baselines left —
  the untracked one deleted by path, the tracked one restored via `checkout` (another fixture commits the baseline first, specifically testing the restore-not-delete half).
  With `--keep-on-red` the opposite: HEAD stays at the new SHA, the module_budget baseline stays together with the scene.
- Landing tree has only `test_surface.py` as a ledger gate ⇒ states "skipping module_budget.py (no such gate in the landing tree)",
  the other still refreshes, rc0.
- `--deps-report`: offline ⇒ "dependency report: skipped by --offline"; no `Cargo.lock` ⇒ "no Cargo.lock, skipped";
  lock exists (zero-dependency package really ran `cargo generate-lockfile` to produce one) ⇒ runs `cargo update --dry-run`, `Cargo.lock`
  byte-identical, rc unaffected; without the flag ⇒ no dependency report line. Both `--check` and `--apply` are wired.
- 3 mutation counter-proofs: removing the mirror ⇒ 4 items red; landing before judging ⇒ 6 items red; removing the dirty-change guard ⇒ 1 item red.
  Changing `run_gates(judge=root)` to `judge=q` is an **equivalent mutant** (byte-identical after mirroring), not registered.
- Payload cargo config (fixture uses `build.rustc-wrapper = { path = "boom", args = [...] }`, a shape that "makes cargo error out naming the file
  on first read") measured: `--check` names surface and key but stays green (rc0, zero writes);
  `--apply` rc1, main checkout HEAD untouched, `.cargo/` didn't come in; the copy's copy is stripped before running gates (receipt
  `副本隔离`), after stripping `cargo fmt --check` is green ⇒ gates can't read the payload config; conversely when this config **does land** in the
  worktree the same gate judges red ⇒ the read surface is not just on paper. `--allow-payload-cargo-config` lands and records "not isolated".
- Two other shapes measured: payload's `.cargo/config.toml` is a **symlink** (mode 120000 in tree, the object reads back as just a path)
  ⇒ parse failure treated as worst case, `--apply` rc1, HEAD untouched, `.cargo/` didn't come in;
  a **nested** `member/.cargo/config.toml` with execute keys (gates run with the copy root as cwd, so they couldn't read it anyway) ⇒
  before landing likewise names file and key and refuses. Path criterion matches by segment: a `config.toml` not under `.cargo/` is not a cargo config.
- Cargo config mutation counter-proofs all 6 caught: not stripping the config ⇒ 4 red; not blocking even with execute surface ⇒ 3 red; recognizing keys by leaf only
  ⇒ 5 red; `.cargo/` path criterion only checking the first segment (missing nesting) ⇒ 1 red; treating same-as-before as a new surface (false red)
  ⇒ 1 red; fail-open on unreadable (treating as no keys) ⇒ 2 red.
- fmt coverage (real repo): plan 60 packages (50 root members + 10 packages of `third_party/trit-db`);
  `cargo fmt --all -v` and per-package `-v` each print a set of 567 files, zero difference both ways ⇒ coverage equals `--all`.
  The old criterion (only 50 root members) covered 539 files, **missing 28 files**, all in those 10 out-of-workspace packages
  — the "local green, CI red" false-green class.
- Payload ledgers (real repo self-comparison): all three ledgers readable, `problems=[]`; end-to-end 7 scenarios each rc1 + HEAD untouched +
  naming specific entries (cap raised / count lowered / byte floor lowered / drive-path cap raised / ledger deleted / unreadable JSON /
  unreadable shape), all three tightened ⇒ rc0 lands. Mutation gate adds 7: fmt not running out-of-workspace path deps, four kinds of ledger
  regressions not judged red, unreadable shape fail-open, deleted ledger not counted as regression.
- Append-only ledgers (real repo self-comparison): 117 manifests (116 `scripts/mutants/*.json` + `.agent/checks/registry.json`)
  compared entry by entry, `problems=[]`; end-to-end 9 scenarios (deleted while code still exists / `--allow-ledger-drop` allows /
  deleted together with files / coverage undecidable / registered scope has no files / unreadable shape / appended entries / whole manifest deleted).
  Mutation gate adds 12: build gate not run, red build gate allowed, `--all-targets` dropped, payload cargo config not stripped before build,
  target landing in shared directory, build gate timeout treated as green, deleted entries not blocked, undecidable coverage fail-open, unreadable shape blocks,
  `--allow-ledger-drop` not allowed, whole manifest deleted not counted as regression, this surface not wired into `--apply`.
- Payload build gate (real repo): all 50 packages present in the copy (`cargo metadata --no-deps` packages=50, `crates/` 50 entries,
  `.gitattributes` has no export-ignore), `cargo check --workspace --all-targets --locked` cold target
  **all green in 50.2 seconds**, 130 `Checking` lines, zero warnings; target landed in the copy's own scratch directory 0.83 GB, deleted with the
  copy after use (`cleaned: True`). Going through the environment's shared `CARGO_TARGET_DIR` takes only 21.0 seconds, but that is exactly the shape
  of two sessions fighting over the same target lock, so that is not the default.
- Single-instance lock (real fixture): live pid lock on same host ⇒ rc1, HEAD untouched, lock file untouched; pid dead ⇒ receipt
  「接管：旧锁 pid=… 已不在了（残留锁）」 and lands as usual, lock deleted after use; lock written as non-JSON ⇒ rc1 with path;
  lock written for another host ⇒ rc1; `--check` seeing a live lock only adds one reading line, rc unchanged, doesn't grab lock, ledger not written.
- Update ledger (real fixture): one `--apply` appends `start` / `end` two lines outside the repo (no ledger file in the repo);
  end line carries rc / old→new / post-landing HEAD / gate receipt; start line carries branch and allow flags (`["--offline"]`);
  `--no-history` lands as usual with row count unchanged; occupying the ledger path with a directory ⇒ rc1, HEAD untouched, lock also released.
- Alignment preview (real fixture): local-side red and payload-side red both visible (merge tree has both sides); both sides change the same spot ⇒ reports conflict and
  **does not run gates**; all green ⇒ states all green while diverged still rc1; repo `count-objects` identical before and after (fixture 13 → 13).
  The merge tree must be exported outside the repo: with `GIT_OBJECT_DIRECTORY` measured 25 → 25, without it 36 → 37. (Gate: `scripts/self_update.py`)
- Build gate levels (real fixture, zero-dependency crate): `--payload-build clippy` ⇒ receipt
  `cargo clippy --workspace --all-targets --locked --offline -- -D warnings` green; `nextest` ⇒
  `cargo nextest run --workspace --locked --offline` green (really ran that 1 payload test); wrong level ⇒
  rc2 and not a single gate runs. The `nextest` assertion **changes shape by local probe**: if `cargo nextest` is found, pin "really runs and green",
  if not found (CI runner doesn't have it), pin "level can't start counts as red, receipt names nextest" — product behavior unchanged (not run does not equal green),
  but the assertion doesn't premise on whether the tool is installed; otherwise the baseline self-test would go red on such machines and the mutation gate would give no verdict on a single mutant.
  Both branches were run locally: with `cargo-nextest` installed 148/148; removing nextest's `WinGet\Links` from PATH
  (probe rc101, `cargo` still there) and re-running still 148/148, taking the else branch.
- Receipt encoding (real fixture): python gate subprocess receipt can read its own `PYTHONIOENCODING=utf-8`;
  `_decode(b"\x80abc")` doesn't crash the stack; Chinese bytes under the local preferred encoding decode back to the original text.
- Trial surface matches CI (real repo = this repo's main checkout, judge = current tree): 2026-12-25 readings, CI literally names **64** `scripts/*.py`, the trial surface actually runs **21**,
  exempt **43**, unmanaged 0 / empty reasons 0 / stale 0. Last line
  `门 审面对齐 CI: 绿（CI 点名 64 个 scripts/*.py，审面真跑 21 个，豁免 43 个）`.
  At initial acceptance (16 python gates) one `run_gates(cwd)` round took **62 seconds**, 18 receipt lines (16 python gates +
  `cargo fmt --check` 64 packages + this alignment); timed item by item in a `git archive` copy without `.git`, total **32.8 seconds**, all rc0,
  slowest `alloc_guard.py` 17.5 seconds, the other 15 total 15.3 seconds. After the same round, per-file reconciliation of the copy
  (4293 files' size / sha1 / mtime): 0 added, 0 deleted, 0 content changes, not even mtime touched ⇒ the trial surface's "read-only" is measured.
  Of these gates only `publish_graph.py` calls `cargo metadata` (no compile, no payload execution); all the rest is static parsing.
- Mutation gate full re-run (68 items, reconciled across 12 shards): **68/68 caught — 67 pinned by assertions + 1 crash-red**,
  0 survived, 0 timed out, 0 inconclusive; every shard's receipt carries "wrap-up self-proof: all 1 modified file returned to its starting state".
  Two to name: `python 门不带 PYTHONIOENCODING` was **alive** on `9680f89d` — the shard process itself carried
  `PYTHONIOENCODING=utf-8`, and that self-test got by on environment inheritance; `33d8070f` first strips this variable in the self-test,
  and the same mutant is then judged `147/148`, named as failure. `更新台账不写` was previously recorded only as crash-red — the self-test's `rows21()` reads an empty
  ledger and throws `FileNotFoundError`, the assertion had no chance to speak; `bf824c81` makes it return `[]` for an empty ledger and changes it to an assertion naming
  (clean tree `--only 更新台账不写` re-run: `实际 ([], True, False)`, rc0).
- Mutation gate full re-run (74 items this round, registry 68 → 74): CI `mutation (changed crates)` runs the whole package in one go,
  summary **assertions caught 73 + crash caught 1 = 74, 0 survived / 0 timed out / 0 no output / 0 unnamed / 0 false kills**;
  the crash one is still `回执解码异常类型写错`. 6 new ones (all carrying "审面对齐") caught and named individually, among them
  `审面对齐只跑清单头一道门` landed on the assertion "existing python gates really run (green)" (141/156 that round; the expanded
  gate list cut down to one ⇒ multiple reading misalignments), not via crash. Locally also ran a sample (`--only 审面对齐 --parallel 3`,
  3 lanes of independent checkouts, 2065 seconds): **6/6 caught, crash 0 / hang 0**, consistent with CI's verdict.
  That CI step also counter-proved the shape fixed in the previous round: the runner had no `cargo-nextest`, the baseline self-test was still 156/156 and gave its verdict as usual.
- Aligning with origin/main (60 commits, `3134aa49`): this branch touches only 6 files, **zero overlap** with main's 399 changes
  ⇒ merge conflict-free. Merge tree readings: `--check --offline` rc0 (receipt "local ahead of origin, no update needed"),
  `cargo fmt --check` **62 packages** all green (60 before alignment; main brought in 2 packages), six gates all green (module_budget
  2176 files / docs_hygiene 150 docs / hazard_gate 2068 files / layers 50 crates), zero-write self-proof byte-identical,
  self-test still 148/148.
- The module_budget / test_surface / layers that the preview judged red at the time were **not a payload problem**, but the judge carrying old baselines:
  `--align-preview` follows the judge-first-then-land stance and uses the **current tree's `scripts/`** as judge, and the current tree's two baselines were still at
  2020 files; judging the "payload + local commits" merge tree (2176 files, new crates) with them is necessarily red. The merge brought in main's updated
  baselines along, and the same gates went green ⇒ a preview red must be read as "alignment needs to take the baselines along", not as "red is in the payload".
- main's new `output_write_gate.py` scans only `crates/**/src/**/*.rs` for bare `fs::write(` /
  `File::create(`; the baselines have no python-side entries ⇒ the two write points of the single-instance lock and update ledger (landing under `TRIT_AUDIT_ROOT`)
  **are not inside its trial surface**; don't take this gate's existence as proof it reviewed the new write points.

Step one (`--check`) measured readings:

- Self-test 22/22: fixture git repos really run fetch/clone/push, covering clean up-to-date / dirty tree named / behind fast-forwardable /
  diverged prints divergence point / detached / offline without origin / fetch failure / `cargo fmt --check` red and green /
  python gate red and green / zero-write byte-level self-proof.
- Mutation 6/6 all caught: dirty tree not blocked / diverged not blocked / detached not blocked / check doesn't fetch / red gate not judged red /
  fmt uses write mode (zero-write self-destructs).
- Gate list picked by existence: `cargo fmt --all -- --check` + module_budget / test_surface /
  docs_hygiene / doc_pointers / hazard_gate / layers; empty set states plainly "not green".

- `--preview` (measured 2026-12-11): one commit behind, payload adds an unregistered script ⇒ without flag rc0 (new tree not judged),
  with `--preview` rc1 and names `test_surface`; `git status --porcelain` identical before and after (copy outside the repo).
- Proof integrity (`lean_axioms.py`, measured 2026-12-11): real repo 55 `.lean` files, 562 theorems,
  0 `sorry`/`admit`, 0 `axiom`, 20 `native_decide` against baseline 20 ⇒ green; add one line
  `by sorry` to any file ⇒ rc1 and names `路径:行` (in the same tree `lake build` is still rc0 — this gate covers exactly what compilation can't).
  One more `native_decide` without touching the baseline ⇒ red; `--update` without `--force` refuses to raise the baseline, only `--force` writes it.
- Proof-domain dead entries (`lean_scope.py --verify`): real repo 12 patterns all hit ⇒ rc0; put back a nonexistent path like
  `scripts/wsp_lean_align.py` ⇒ `dead=…` and rc1. Also fixed a bug where `lstrip("./")` in `normalize()`
  would eat the `.github` prefix (such patterns previously seemed to hit while actually matching as `github/…`).
- Unproven surface listed separately: trit-wspace paths in `.github/lean-pending.txt` no longer enter the proof domain; the lean job prints a
  notice every round; changing these paths no longer yields the false reading "ran other proofs and got green". The list itself has a gate too
  (`lean_scope.py --verify`): file missing / dead entries matching no tracked file / overlap with the proof domain
  (same path claimed both proved and unproved) are all judged red; when changing pending paths the lean job runs `align`:
  `wsp_lean_align.py` + building only `WspVectors`, no proofs, no pretending green. (Gate: `scripts/lean_scope.py`)
- **File-splitting blind spot**: if a Rust file hit by the list declares `mod foo;`, the `foo` submodule must also be hit by scope or
  pending; `repair/**` split out of `repair.rs` was therefore added to pending,
  and `zcheck`'s split-out submodules were added to scope. Only `mod tests;` is skipped (tests don't change the proof semantics). This is judged directly by
  `lean_scope.py --verify`, not relying on people remembering to edit the list. (Gate: `scripts/lean_scope.py`)

## 6. Unproven items

- Ledger regeneration is wired into `--apply` (`--refresh-ledgers`, off by default): after landing run `module_budget.py --update` and
  `test_surface.py --update`; either red ⇒ remove the baselines this command wrote by path, then roll back by default. **Measured in real repo (A462)**:
  `module_budget --update` rc0, 2020 files, zero diff; `test_surface --update` rc0, only one real change
  (`crate/trit-data` 104→109, ledger 5 entries behind). It doesn't judge red but dirties the worktree, and `--apply` is ff,
  no commit to carry it away ⇒ stays off by default; if needed, a human commits that delta separately after landing.
- Dependency upgrades are still fully human-reviewed: `--deps-report` only outputs readings from `cargo update --dry-run` (no lock write, no red judgment,
  `--offline`/no lock says skipped); actually bumping the lock is still up to a human (CI side is covered by the `deps_lock` gate against drift).
  **Measured in real repo (A462)**: 72 pending updates, 9.2 seconds, `git status` byte-identical before and after ⇒ changed to **on by default**
  (`--no-deps-report` turns it off); reading shape is line-by-line `Updating <name> vX -> vY` followed by one line "…and N more".
- `trit-vcs` already implements ff-only `branch update` (§3.1, `bfxh/trit-vcs#81`), the main-repo side is **not wired yet**;
  the update source is still `origin/<base>`'s Git ref. The release chain already added `scripts/release_verify.py`: tag signatures verified via
  GitHub API, `SHA256SUMS` reconciled byte-for-byte against release files, `release.yml` hard-blocks before releasing; but `self_update`
  itself still doesn't verify tag signatures or release artifacts (tag signatures are judged by the merge gate side, §4: report only by default, blocked only with
  `required_signatures` on).
  Required checks are half-covered by the merge gate (§4: required checks present + judged SHA bound), but those two
  **only take effect through `gitflow merge`** — clicking merge on GitHub's page, or pushing directly to main, bypasses it;
  **anything merged into main still gets executed on the next `--check`** (then the judge is the current tree itself).
  Judge-first-then-land only plugs self-judgment at "the moment of landing".
- Payload's `.cargo/config{,.toml}`: **both the trial and landing sides plug the read surface; the execute surface is only plugged at the build-gate layer**. The copy's
  copy is stripped before running gates; before landing blobs are compared, and execute/source-fetch keys prevent landing (§5). `--allow-payload-build` runs
  `cargo check` in the copy — that step **really executes** build.rs and the payload-specified wrapper/runner, so it's off by default, requires explicit allow,
  and the payload config in the copy is likewise stripped before building. What wasn't tested is "the build gate really runs payload-specified programs": the fixture only proves
  "after stripping the config it still builds green"; the converse (red without stripping) is pinned by the mutation gate's "build gate doesn't strip payload cargo config".
  A nested `.cargo/config.toml` in the payload can't be read by gates (cwd is the copy root), but it lands into your tree ⇒ this is
  blocked by the pre-landing blob comparison; unreadable symlink shapes are also treated as worst case. One other unplugged spot: if an **ancestor directory** of the copy
  has `.cargo/config.toml` (above TMPDIR), gates and build gate can still read it; that's local environment, not payload —
  for now only **reported and named**, not blocked; after `--allow-payload-cargo-config` lands, the user bears the same reason.（Gate: `scripts/self_update.py`）
- The quarantine copy has no `.git`: **already hit once** — `privacy_scan.py` run bare needs `git ls-files` for the public surface; in a copy without `.git`
  it measured rc1 (`privacy: 需要在 git 仓库里跑`) ⇒ it goes on the exemption list, not the trial surface. When wiring such gates in the future,
  either give the copy minimal git metadata first, or keep exempting; "gate is green in CI" does not equal "gate can run in the trial surface".
- **Trial-surface alignment with CI only aligns "workflow literal mentions"**: it reads `scripts/<name>.py` in non-whole-comment lines of `.github/workflows/*.yml{,.yaml}`.
  Three classes are outside the reading surface: ones CI enumerates dynamically (`mutation.yml` finds scripts with `--self-test` by diff;
  `self_update.py`'s own baseline self-test runs this way ⇒ it's not on this list), ones with incomplete paths (variable concatenation,
  `tools/<name>.py` and other non-`scripts/` prefixes), ones appearing only in whole-line comments. Conversely, references after **inline** `#` are counted as
  named — the direction is "require more to be managed", not "let more through". So this gate blocks "added a step to CI but forgot to change the judge",
  not "CI runs the same gate a different way". Really runs 16 / names 40 ⇒ the readings of another 24 gates still only exist on the CI side.
  The cost must be stated: **when one commit both adds a CI step and the judge name list**, the judge-first-then-land step uses the old list ⇒ this update round judges red
  (same root as the preview's "judge carries old baselines"); the order is: land the "list-only change" commit first, then the "add CI step" commit.
- The ledger surface now covers three ratchet ledgers + two append-only manifests (`scripts/mutants/*.json`, `.agent/checks/registry.json`).
  Append-only ones judge by "deleted entry still covers existing code", deletion itself is legitimate; **unreadable shape only reports, never blocks**
  (if blocked, the judge could never learn new shapes; dirty tree can't change the judge, changing it becomes "locally ahead"). The three ratchets are the opposite:
  unreadable shape is treated as worst case, so trees writing ledgers in private shapes beyond `caps` / `over_budget` get blocked —
  changing shape requires changing this surface at the same time; landing can only be a manual fast-forward.
- The payload build gate's coverage is **still not equal to CI**: `--payload-build` now has three levels (`check` / `clippy` with
  `-D warnings` / `nextest` really running payload tests), narrowing "just guarantees it compiles" a lot; CI still has doc tests,
  per-package feature builds (`trit-gpu`, `trit-parts-3d`, wasm target) without corresponding levels.
  Also the `--check` side only runs when fast-forwardable (up-to-date / locally ahead has no payload to compile).
  The `nextest` level has one more uncertainty: **it depends on the machine running the judge having `cargo-nextest` installed** (CI runner doesn't).
  Assertions change shape by local probe, so when "not installed" this level's coverage of payload test code is **zero** — that probe itself also has no
  mutant of its own (still none after expanding to 74 this round), only held by the shape of the if/else branch assertions.
- **The single-instance lock's "alive" verdict is conservative**: Windows uses `OpenProcess` to probe the pid — a process that already exited but still has an unclosed handle
  is judged **alive** (measured: after `Popen` then `wait()` without closing handles, `_pid_alive` is still true).
  In that shape the lock keeps refusing, and the receipt names pid and path for manual cleanup; this is the cost of fail-closed, not a missed judgment.
  Cross-machine locks and unreadable locks are likewise always refused (undecidable liveness ≠ no other session). (Gate: `scripts/self_update.py`)
- **The update ledger is a new trust surface**: it lives outside the repo, can be manually modified or deleted; the judge never reads it (audit only);
  the cost is `--apply` is no longer zero-write from now on (`--check` still is). An unwritable end line only reports, never rolls back — landing already happened,
  no rollback for bookkeeping.
- **Alignment preview exercises a hybrid tree**: `merge(本地, origin)` contains both payload and your local commits; semantics are more complex than the pure payload;
  the preview **does not judge red** (diverged still rc1), and cannot replace "re-run gates after aligning". When `merge-tree` has conflicts it doesn't run gates
  — a tree full of conflict markers as gate readings only gives false red/false green. Only writing the merge tree into a temp object store outside the repo preserved
  `--check`'s zero-write (measured: with `GIT_OBJECT_DIRECTORY` the repo's `count-objects` 25 → 25, without it 36 → 37).
- Auto-rollback only triggers when "this update itself judges red"; untracked files left behind after a red judgment are not deleted (prefer keeping the scene).
- The Lean gate's coverage only reaches paths listed in `.github/lean-scope.txt`: one missing line in the list (new crate / new generator)
  gets silently skipped — "unreadable list ⇒ run everything" has a fallback, "list missing one line" still has no independent counter-proof.
  `lean_scope.py --verify` catches the other half: a pattern matching no tracked file (typo / directory moved / file deleted) is judged red, run by CI every round;
  the unproven-surface list is reviewed by the same set (missing / dead entries / overlap with proof domain).
  It still can't catch "should have been added but wasn't" — adding a generator still requires adding to the list at the same time.
- **trit-wspace only claims a small piece; don't treat the whole crate as verified**: the ternary weight semantics of `src/trit.rs`
  (negation involution, integer readings, `ofInt` / `toInt` / `sign_of`) are covered by `lean/TritFormal/WspCore.lean`,
  and aligned by `WspVectors.lean`'s Rust-executed vectors via `decide`; patch transactions composed of `SetTrit` are covered by
  `WspPatch.lean` (whole-batch out-of-range ⇒ `none`, no half-applied state); the undo surface is covered by `WspJournal.lean`
  (seven `Edit` variants: `SetTrit` / `SetBias` / `SetScale` / `NegateRow` / `SwapRows` /
  `SetTile` / `FillTile`). `applyAllWJ` logs in forward order, `Journal::undo` writes back in reverse order,
  `applyAllWJ_revert` proves exact bit-wise restoration, `applyAllWJ_length` proves log length equals edit count;
  point-wise/`SetScale` and tile edits store old values, `NegateRow` stores none and relies on `WspRow.negateRow_revert`'s
  involutive undo; `SwapRows` stores none at the base layer and relies on `WspSwap.swapRows_revert`'s involutive undo,
  but that theorem only reaches `w` / `b` / `scales`; `bias_f32` is not in `WspJournal`'s model;
  `SetBias` in Rust's `set_bias` clears the whole layer's `bias_f32`; `Undo::Bias` now stores the old
  `bias_f32` and writes it back via `restore_bias_f32` on undo, pinned by `tests/journal_bias_f32.rs`;
  on the Lean side `WF32Layer.setBias_revert` covers single full-layer undo.
  `SetTile` / `FillTile` store rectangular old-value tables, restored whole-layer via `WspTile.setTile_revert` / `fillTile_revert`
  and `writePairs_restore`.
  `SetScale` treats f32 as a 32-bit bit pattern (`UInt32`): `WspCore.setScale` does positional writes,
  `scaleBitsValid` decides finite positive numbers exactly by sign bit/exponent bits/nonzero, `setScale_revert` writes back the old bit pattern;
  no f32 arithmetic. On the Rust side `journalCases` / `netJournalCases` really run apply→undo, generators assert
  `net.layers()` whole layers (including `bias_f32` / `scales`) equal layer by layer; but Lean comparison only has the
  `w` / `b` / `scales` triple: `journalCases`'s `afterS` / `revertS` and `netJournalCases`'s per-layer triples bring scale bit patterns into Lean comparison;
  `bias_f32` is still only covered by Rust's `assert_eq!(net.layers(), full)`, not Lean-proved. There are also illegal scale bit patterns
  (Inf/NaN) cases verifying both sides refuse them.
  `WspPatchAll.lean` transcribes `ops::validate_one`'s guards for the seven edits into `validateW`:
  `applyW_isSome_iff_validate` proves single success ⇔ validated, `applyW_step` / `applyAllW_step`
  prove row count, column count, and well-formedness unchanged after a successful step/batch; `applyAllW_isSome_iff_forall_validate`
  further proves whole-batch success ⇔ every edit passes `validateW` on the original layer (corresponding to `Patch::validate`'s pre-validation),
  `validChain_iff_forall_validate` aligns "validate in execution order" with whole-batch pre-validation.
  `WspNetEdit.lean` then brings `Edit.layer` in: `WNet` is a list of layers, `WLayeredEdit` carries a layer index,
  `validateAt` checks the layer exists and passes `validateW`; `applyAt_isSome_iff_validateAt` proves
  single layered edit success ⇔ validated, `applyAt_wf` / `applyAt_length` preserve whole-network well-formedness and layer count,
  `applyAllAt_isSome_iff_forall_validateAt` proves whole-batch cross-layer edit success ⇔ every edit passes
  `validateAt` on the original network (corresponding to `Patch::validate`). `WspUsize.lean` separately models 64-bit `usize`'s
  `checkedAdd` / `checkedMul`, `tileFitsChecked`, `validateWChecked` and the guarded
  `applyWChecked`: `applyWChecked_isSome_iff_validateWChecked` proves overflow inputs are rejected at the gate,
  `validateWChecked_imp_validateW` / `applyW_isSome_of_validateWChecked` prove that once checked passes, the old `applyW` definitely succeeds.
  `WspTileChecked.lean` swaps the tile branch's apply path to the checked version: `setTileChecked` / `fillTileChecked` execute directly guarded by
  `validateTileChecked` / `tileFitsChecked`, `applyWStrict` in
  `.setTile` / `.fillTile` branches uses these two definitions (not passing the gate then calling old `WspTile`);
  `applyWStrict_isSome_iff_validateWChecked` proves success ⇔ checked validation,
  `setTileChecked_eq_setTile` / `fillTileChecked_eq_fillTile` prove that on passing they are bit-identical to old
  `WTile.setTile` / `fillTile`, and `applyWChecked_eq_applyWStrict` further proves
  "gate validation + old apply" and the strict path behave identically on all inputs. `WspNetEditChecked.lean`
  then wires checked validation to multiple layers: `validateAtChecked` / `applyAtChecked`'s in-layer apply goes directly through
  `applyWStrict` (tile branch is `setTileChecked` / `fillTileChecked`),
  `applyAtChecked_isSome_iff_validateAtChecked`, `applyAtChecked_wf` /
  `applyAtChecked_length`, and `applyAllAtChecked_isSome_iff_forall_validateAtChecked`.
  `WspTileLoop.lean` then fills in `Journal::undo`'s tile branch: Rust is a per-trit `set_trit` loop; Lean's
  `tileLoopPairs` generates the same `(下标, 值)` table in row-major order, `tilePairs_eq_loop` proves it matches
  `tileIndices` item by item, `setTileLoop_eq_setTileValues` / `fillTileLoop_eq_setTileValues`
  prove the loop and tile write are bit-identical; `readTile_eq_flatMap` also brings in Rust `snapshot`'s row-wise readings.
  Therefore `edit.rs` (including `edit/**`) moves from `.github/lean-pending.txt` into
  `.github/lean-scope.txt`: the seven `Edit` validation, application, undo, and tile loop ↔ tile write all have models,
  no longer relying only on the apply path's checked gate. See `WspPatch.lean` separately for the whole-batch transaction's `SetTrit` version. Row negation's atomic semantics are covered by `WspRow.lean` (`negateFrom`
  element-wise negation, `negateFrom_double` twice returns the original string, `negateRow_revert` whole row twice returns the original layer);
  row swap's atomic semantics are covered by `WspSwap.lean` (`swapW` polymorphic over any payload, `swapW_revert`
  twice returns the original string, `swapRowsAt_wf` preserves well-formedness, `swapRows_revert` returns to the original layer; `scales`
  also permuted by row). But `swapRows_revert` only covers `w` / `b` / `scales`: `bias_f32` is not in
  `WLayer`. The full layer is covered by the same file's `WF32Layer`: `biasF32` as an optional list of bit patterns,
  `swapAt` permutes base layer and `biasF32` together, only `WF32Layer.swapAt_revert` / `swap_revert`
  prove the full layer including `bias_f32` returns to the original layer twice; `swapBias_length` likewise guarantees the
  added-bias row count is unchanged. `swap_rows_f32_vector` uses `decide` to cross-check `tests/swap_rows_f32.rs`'s
  `1.5 / 2.5` and `0.25 / -0.75` four bit-pattern groups. Without `WF32Layer`'s theorem, one must not call
  `swapRows_revert` whole-layer restoration.
  Tile edits' atomic semantics are covered by `WspTile.lean` (rectangular indices row-major,
  `tileIndices_nodup` guarantees no duplicates, `tileIndices_bound` guarantees no out-of-bounds in a well-formed layer,
  `setTile` / `fillTile` guards explicitly check zero rows/cols/out-of-bounds/`values` length). Multi-layer undo is covered by
  `WspNetJournal.lean` (`Edit.layer` locates, `applyAllNJ`'s log entries carry layer indices, cross-layer reverse write-back
  always restores the whole layer table, `netJournalCases` really runs a two-layer network and compares snapshots layer by layer). For full-layer multi-layer logs see also
  the same file's `WFLayers` / `applyAllNFJ`: log entries are `(layer, WF32Back)`, `SetBias` records old
  `biasF32`, `SwapRows` swaps `biasF32` along at the target layer, `applyAllNFJ_revert` proves the whole network restores layer by layer
  (including `biasF32`); `f32NetJournalCases` really runs a two-layer network and compares full snapshots layer by layer. Adjacent-layer
  `rows = cols` and `sign(Σ w·x + b)` per-layer forward are covered by `WspNet.lean` (including `none` when input length mismatches),
  the real output of a two-layer network and Lean recomputation are compared in the same vector table's `netCases`; batch forward
  `forwardBatch` aligns with `mapM id` (`forwardBatch_length` / `forwardBatch_eq_mapM`),
  the generator asserts `Net::forward_batch` matches collecting row-wise `forward`.
- **f32 definitions are fixed (the boundary of full-layer restoration)**: WSP's f32 is claimed in three layers, and a theorem must name which layer it falls in: (gate: `scripts/lean_scope.py`)
  - **Stored bit patterns (provable)**: `scales` and `bias_f32` are `UInt32` bit patterns in Lean, only positional writes
    and row permutations, no f32 arithmetic. `SwapRows` must permute `w` / `b` / `scales` / `bias_f32` together;
    proving only the `w`/`b` involution **does not count** as full-layer restoration. (Gate: `lean/TritFormal/WspJournal.lean`)
  - **Sign behavior (provable, but only up to `sign`)**: ternary forward `sign(Σ w·x + b)` uses integer accumulation only; `scales`
    only appear as positive scalars, positive scaling does not change signs; `bias_f32` does not enter the sign criterion. Any "behavior unchanged" holds only in this
    sense.
  - **Raw f32 readings (unproven, still pending)**: f32 accumulation in `Layer::raw` / `forward`, `scales`
    multiplication, `bias_f32` values are all unmodeled, `net.rs` stays in `.github/lean-pending.txt`; one must not use
    theorems from the first two layers to pass as the third. (Gate: `scripts/lean_scope.py`)
  - **Current claim scope**: what `edit.rs` claims in scope is `w` / `b` / `scales`. `bias_f32`'s
    Rust undo is already filled in (`Undo::Bias` stores the old bit pattern, `restore_bias_f32` writes it back), and Lean's
    `WspJournal.lean` full-layer batch log is wired: `WF32Back` distinguishes ordinary records, `SwapRows` self-inverse records
    and `SetBias`'s old `biasF32`; `applyAllWFJ` logs all seven `WEdit` uniformly,
    `applyOneWF_undo` / `applyAllWFJ_revert` / `applyAllWFJ_length` cover the full layer (including
    `bias_f32`). `journal_setBias_f32_vector` cross-checks `tests/journal_bias_f32.rs`,
    `journal_swapRows_f32_vector` cross-checks `tests/swap_rows_f32.rs`. On the CI side
    `examples/lean_vectors/f32_journal.rs` really runs `Patch::apply` / `Journal::undo` to generate
    `f32JournalCases`, and `f32_journal_agree` runs `decide` over all of them, preventing drift between bundled vectors and Rust. On the multi-layer side
    `WspNetJournal.lean`'s `applyAllNFJ` / `applyAllNFJ_revert` cover the whole network (log entries carry layer indices,
    `SetBias` keeps old `biasF32`), `examples/lean_vectors/f32_net_journal.rs` really runs a two-layer
    `Patch::apply` / `Journal::undo` to generate `f32NetJournalCases`, and `f32_net_journal_agree`
    runs `decide` over all of them. But `applyAllWJ_revert` is still a base-layer `WLayer` theorem,
    and `applyAllNJ` does not include `biasF32` either; one must not pass them as the full layer.
  `net.rs` (including `net/**`)'s f32 readings/`scales` multiplication, `repair.rs` (including `repair/**`),
  `wsp2.rs` are still in
  `.github/lean-pending.txt`,
  the lean job prints a notice every round; changing them runs WSP vector alignment (narrow gate), but **alignment is not proof**. The precondition for moving back into the proof domain
  is that the model first covers the corresponding semantics, not writing the path back into the list. (Gate: `scripts/lean_scope.py`)
- **The edit surface has an exhaustive ledger**: `crates/trit-wspace/tests/lean_coverage.rs` does an exhaustive `match` on `Edit`;
  adding a variant without classifying it fails compilation; currently all seven variants are `Modeled`, the unproven set is empty. Any future unproven variant
  must be named individually in `.github/lean-pending.txt`, and the set-change test also goes red. Prevents "the update mechanism" from quietly
  growing new edits while the proof domain doesn't know. (Gate: `scripts/lean_scope.py`)
- The integrity gate only judges "any sorry/axiom, did native_decide grow", not whether the theorem **speaks about** Rust's semantics;
  those 20 `native_decide` uses still trust the compiler (kernel doesn't check), the ratchet only guarantees it doesn't grow.

- The zero-write self-proof is a defensive assertion: when the tool writes no files it's always green, with no independent counter-proof (equivalent mutants not registered).
- Of the 74 items **only 1 is still crash-red**: `回执解码异常类型写错` (`except UnicodeDecodeError` replaced with
  `LookupError`) — it proves removing the guard explodes, not that an assertion pins it. To pin it you'd need the self-test's `run_main` to swallow
  in-process exceptions from `main()` and fold them into rc/receipt, which changes the judgment shape shared by all items (the whole crash reading class would disappear) ⇒ after changing, a full re-run is required; this round didn't touch it, still disclosed as crash-red (CI already ran all 74: 73 assertion-caught + 1 crash-caught, 0 survived). The other one, `更新台账不写`, was turned into an assertion-named failure in `bf824c81`; after naming it
  the self-test still stops at the next `rows21()[-1]` (an empty ledger has no row to read), and the gate records the first `FAIL`. (Gate: `scripts/mutation_check.py`)