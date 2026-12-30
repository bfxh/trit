# trit-vcs Branch and Update Issue List (Main-Repo-Side Observations)

Status: **record only, do not fix** (user asked for the document first). The five former "to investigate" cells were answered in §2 and §3 (ledger A458, one source survey, target commit `32cda1b9`); such conclusions drift with commits on the other side, re-computation rules in §6.

Follow-up (`bfxh/trit-vcs#87`, `89b1569`): branch-dimension ACLs (token line `allow=/deny=`, 403 `ref_forbidden`) and non-fast-forward reason-code split (`non_fast_forward_behind` / `non_fast_forward_diverged`, HTTP still 409) see `bfxh/trit-vcs#87`; the "not done" descriptions in §1.2, §2.1, §2.2, §3.2, §4, §5 are outdated, defer to this section and §7; the main body of §2/§3 keeps the original `32cda1b9` survey as-is.

Target: `bfxh/trit-vcs` (already split out of the main repo; the main repo keeps only pointers and cross-repo records).

## 0. Conventions

Each item is labeled with its source:

- `账本`: existing records in `_handoff/LEDGER.md` / `CHANGES.md`;
- `实测`: directly reproducible on the main repo's worktrees;
- `源码`: implementation read in the `bfxh/trit-vcs` repo, with commit; **that is another repo**, line numbers drift with its own commits, so use it only as "where to look", not as evidence. Every item labeled `源码` must have been **opened and seen by the author at that line** — retelling (including a survey subagent's report) does not count as measured; A459 was the price paid for one retelling;
- `待查`: implementation details not read, not written as a conclusion.

This file is not a full audit of `trit-vcs`; it only gathers problems hit from the main-repo side in one place so each session does not step on them again.

When citing an external repo, put line numbers **outside** the backticks (like `repo.rs`:272-303): this repo's doc pointer reconciliation gate only parses "a whole backtick span with colon and line numbers" as a pointer, and that form would be judged as "pointing to a nonexistent file in this repo". All filenames in §2 and §3 below are relative to `trit-vcs`'s `src/`, commit `32cda1b9`.

## 1. Confirmed issues

### 1.1 `pull` does not move the client HEAD, nor delete extra files (ledger A344)

- Symptom: `trit-vcs pull --central <path>` only does a tree manifest + sparse materialization; client HEAD/ref unchanged, extra files in the working tree remain.
- Impact: after pulling, "current branch" disagrees with actual files; `pull` cannot finish "updating a branch".
- Suggestion: add `--update-ref <branch>` to `pull`: write the ref only on fast-forward, reject on divergence; report untracked/extra files.

### 1.2 The central repo is another directory (ledger A344)

- Symptom: no network protocol, no auth, no cross-machine claim table; no arbitration when multiple people concurrently update the same ref.
- Impact: concurrent updates may overwrite each other; conflicts are only found manually after the fact.
- Suggestion: write refs with compare-and-swap (reject when old value mismatches), structured failure reasons.
- **Review correction (source `32cda1b9`)**: **two of the three assertions are already stale**. ① "no network protocol" no longer holds — `serve` / `push` / `fetch` are implemented (HTTP + Bearer, `net/mod.rs`:11 onward). ② "no auth" no longer holds either — token at least 16 bytes, constant-time comparison, server does not start without a token configured (`net/mod.rs`:181-236), and the token→actor binding writes the principal into events (`net/mod.rs`:414-441 → `remote.rs`:385-426). ③ "no arbitration" overstates it: arbitration is at the `publish` layer, not `set_ref` — ref writes in the same directory are serialized by a state lock, non-fast-forward rejected (details in §2.1).
- So "add CAS" is not the gap; the survey also lacked two things (`#87` has since added them, see §7): **authorization** (then any token could push any branch, no branch-dimension allow/deny, see §3.2) and **structured reasons** (then "diverged" and "merely behind" were both `NonFastForward`, and main-repo scripts could not tell whether to rerun or stop).

### 1.3 Local branch judgment after squash merge (measured)

- Symptom: after a PR is squash-merged, `git branch -d <feat>` reports "not merged" because history has no ancestry; the content is actually already in main.
- Impact: branch cleanup cannot rely only on `git branch --merged`; many "seemingly unmerged" branches remain.
- Suggestion: rely on PR state (MERGED) + remote branch deleted; check the PR head SHA before `-D`.

### 1.4 A branch can only be checked out in one worktree (measured)

- Symptom: with multiple parallel sessions, `git switch` on the same branch fails; `git worktree add` on the same branch is also rejected.
- Impact: parallel sessions open branches each; naming conflicts/leftovers block new sessions.
- Suggestion: session startup scripts generate unique branch names (`feat/<主题>-<会话id>`); clean up worktrees by PR state at finish.

### 1.5 Parallel branch switching in one worktree drifts the base (measured)

- Symptom: a main-repo worktree's HEAD moved from a self-created branch to someone else's merge commit; `git log main..HEAD` was empty for a while.
- Impact: commits may land on the wrong base; PR diff mixes in others' commits.
- Suggestion: one worktree pins one branch; `git status` clean before switching, and owned exclusively by one session.

### 1.6 No unified entry for release/merge branch naming and cleanup (measured)

- Symptom: `feat/*`, `fix/*`, `docs/*` mixed; temporary worktrees and local branches linger after merge.
- Impact: `git branch` list is noisy; new sessions struggle to tell which branches are alive.
- Suggestion: main-repo scripts unify the "create → push → merge → reclaim" naming and state machine; docs only list rules, do not delete branches for users.

## 2. Three cells investigated (source `trit-vcs` @ `32cda1b9`)

### 2.1 Ref update: lock, fast-forward gate, **no CAS**

- `Repo::set_ref` (`repo.rs`:272-303) is an **unconditional assignment**: it compares no old value and has no expected-value parameter — in git terms, no compare-and-swap.
- But it is not a bare write: `set_ref` first takes the state lock `lock_state` (`repo.rs`:436 → `fslock.rs`:48-77), OS-level advisory flock; failing to take it returns `StateLocked` directly and **does not retry**. Ref writes on the same central directory are therefore serialized.
- The "fast-forward only" gate is one layer up in `central::publish` (`central.rs`:87-105 → `remote.rs`:396-417): take old tip and new head, compute `merge_base`; if the new head is not a descendant of the old tip, reject (`NonFastForward`), HTTP side returns 409 (`#87` later split it into behind / diverged reason codes, see §7).
- So the actual behavior of concurrent pushes to the same branch: if the later one is based on the earlier ⇒ success; if it did not get the earlier commit ⇒ 409 rejected. **No silent overwrite, no auto-merge**.
- The wire protocol has no "which one I thought it was" cell, only `X-Trit-Tip` (`net/mod.rs`:536) — the judgment is based on the old tip the server itself read, not an old value declared by the client.
- Bypassing `publish` and calling `set_ref` directly can indeed silently roll back, as `trit-vcs`'s own tests do (`repo/tests.rs`:677). The three "can it roll back" questions must be viewed separately:
- **Central repo local** `publish --force`: yes, on non-fast-forward it writes a `trit-force-v1` event (`reason=non_fast_forward`), and that event must line up with a successful sync event of the same op_id/side; an isolated force event is red (`central.rs`:106-122、`audit/force_event.rs`:82-95) — rewrites leave no false evidence.
  - **Network path**: explicitly rejected; original wording is "the network does not open --force: fast-forward only moves forward, history rewriting can only be done locally in the central repo" (`remote_cli.rs`:176-178); the server-side ref-writing function has no force parameter at all (`remote.rs`:385-417). ⇒ Going over the network can never move a ref backwards.
  - **Client** `pull --force`: what it allows is **local worktree overwrite** (`reason` is `dirty_worktree` / `non_fast_forward` / `requested`), also writes a force event (`central.rs`:187-263). The division main-repo scripts must remember is "remote cannot roll back, local can overwrite with a trace".
- Ref files are not written atomically via tmp+rename (elsewhere in the same repo they are: `claims.rs`:455-457、`sparse.rs`:79-81); crash recovery relies on transaction snapshots of `refs/**` (`repo/txn.rs`:124-128).
- Tests already pinned: `central.rs`:433 (`state_lock_blocks_publish_and_pull`, both publish/pull blocked while locked), `central.rs`:497 (repeated pull idempotent: should not resend content, no rewrite if already consistent), `central.rs`:679 (`publish_only_moves_a_ref_forwards`), `tests/remote_cli.rs`:341-360 (non-fast-forward returns 409) and :363-379 (network surface directly rejects force). **There is no real cross-process concurrency test** (these are all one command after another, no two processes racing for the same ref).

### 2.2 Divergence detection: done; `merge` is not fast-forward-only

- `merge_base` walks the full parent graph (`repo.rs`:664-673, with `graph.rs`:20 handling more than two parents); divergence is judged as "neither a descendant of old tip nor new head" (`remote.rs`:400). At `32cda1b9` the implementation **did not distinguish** "diverged" from "merely behind/rolled back", all classified as "non-descendant rejected" — the error code received by the main-repo side could not tell the two apart, and that is the real target of §1.2's "structured failure reasons"; after `#87` they are split into `non_fast_forward_behind` / `non_fast_forward_diverged`, see §7.
- `trit-vcs merge` does line-level three-way merge and produces structured conflicts (`merge.rs`:419-428), but **does not touch HEAD, refs, or the index** (`merge.rs`:356-359). The merge result still needs an explicit commit and publish to land, so "merge" itself does not bypass the fast-forward gate.
- Tests: `repo/graph.rs`, `repo/tests.rs`:547 (`merge_base` on a diverging graph), `central.rs`:704-748.

### 2.3 Sparse un-materialized directories: **do not appear at all** in status/diff

- `Kind` only has Added/Modified/Deleted (`worktree.rs`:23-29), no "un-materialized" category; `status_scoped` only compares trees within the prefixes given by `meta.sparse` (`worktree.rs`:126-142、152-166), paths outside the prefixes are neither reported as added/removed nor modified. No placeholder/tombstone concept anywhere in the repo.
- Those 6 deletions only show up truthfully after `sparse --clear` (`worktree.rs` self-test 677、`tests/sparse_checkout.rs`:80-102、`remote/tests.rs`:490). Consistent with self-description (README.md 371-372、`docs/AUDIT-STRENGTH.md` 45), and sparse is not in `state_digest`, TVAB directly rejects sparse (`docs/AUDIT-STRENGTH.md` 419-421).<!-- stale-ref-ok: 外部仓 trit-vcs -->
- **Main-repo-side convention**: `trit-vcs status` reporting "clean" **does not equal** a clean worktree, only "clean within the sparse scope". Any script that uses dirty/clean as a gate condition (e.g. `pull --update-ref`, merge gates) must explicitly clear sparse or write "outside scope unchecked" into the reading, otherwise it takes blindness as a green light.
- **One inference from the survey was retracted** (A459): the original wording was "a full checkout with a stale sparse index silently overwrites changes outside scope". After re-reading `worktree.rs` this does not hold — the dirty check and write-back share the same `prefix` (`worktree.rs`:253); with `prefix=None`, `in_scope` is always true (:113-119), and with a prefix, write-back **skips** outside scope (:286-290). Files outside scope are left untouched on both paths.
- What is truly asymmetric is **pull**: `central::pull` only passes two pre-gates when `prefix=None` — HEAD fast-forward, and any staged changes judged `Dirty` rejected (the comment at the start of `central.rs`:187-215 literally says "on failure not a single byte should move"); **sparse pull with a prefix passes neither**, it directly materializes the filtered list. The `SparseIndex` it writes along the way (`central.rs`:257) has no reader in `worktree.rs` (grep zero hits) — it records "this worktree is only a partial view", but nobody uses it as a guard.
- ⇒ A sparse pull reporting success **does not mean** client HEAD and staged state were not bypassed. The main-repo `pull --update-ref` must add these two gates itself, not assume the other side already judged them.

## 3. The last two cells investigated (same commit survey)

### 3.1 Branch delete/rename: no "branch" event kind in the chain, but **not traceless**

- The event `kind` is a bare `String`, no enum (`journal.rs`:27); the only ref-related one is `"ref"` written by `set_ref_audited_locked` (`repo.rs`:278-303). There is no `delete_ref` / `rename_ref` API anywhere in the repo, and the usage table in `bin/trit-vcs/main.rs`:57-113 has no branch/ref subcommand either. `Kind::Deleted` refers to worktree files, not branches (`worktree.rs`:24-28、`handoff.rs`:274).
- Branch names **do not enter the chain**: at commit time the current branch resolves to an OID written into the payload (`commit.rs`:186; `merge.rs`:281's `MergePayload.source_branch` comment itself says "store OID not name").
- But deletion lights up red: `audit.rs`:240-249 adds `ref_missing` because "the ledger has a `ref` event but the disk lacks this file"; rename shows as `ref_missing` and `ref_unlogged` appearing together (`audit.rs`:228-238), **indistinguishable from "a ref file was deleted by mistake or hand-edited"**. Chain verification itself stays green — `verify_chain` only compares payload `prev` hashes (`revlog.rs`:292-341), refs are only an edge table (`verify.rs`:224-259).
- Replay can compute "which commit a name once pointed to" (`audit.rs`:148-190 recomputes `expected_refs` from `"ref"` events), but no code writes it back to disk; `report.refs` (`audit.rs`:486) only reports the current state, and the only entry is `audit log ref` (`audit.rs`:488-500).
- A real hole: transaction rollback **silently deletes** ref files created by the current operation, appending no event (`repo/txn.rs`:185-197).
- Tests only pin "extra refs on disk get caught" (`audit.rs`:623、`tests/audit_cli.rs`:199); the two kinds `ref_missing`, `ref_mismatch` have **zero hits** in src and tests other than their definitions. Docs also miss them: the issue kind lists in `docs/AUDIT-STRENGTH.md`:505-530 and README.md:24 do not list them. <!-- stale-ref-ok: 外部仓 trit-vcs -->
- Main-repo convention: `trit-vcs`'s hash chain is a **content/commit ledger**, not a **branch ledger**. Do not take "chain verifies green" as "branch history complete". This repo's gitflow squash merge + `delete_head_branch` leaves over there exactly "a merge event with only an OID + a `ref_missing` red" — either accept the red and explain it clearly, or record a separate branch lifecycle on the main-repo side.

### 3.2 Branch protection/permissions: at survey time **auth existed, authorization did not** (`#87` added token-level ref ACL)

> This section's body is the `32cda1b9` survey record; for status after `#87` (`89b1569`) see §7.

- Present: Bearer token, constant-time comparison (`net/auth.rs`:27-46); token too short or not configured ⇒ server does not start (`net/mod.rs`:226-260、`net/tests.rs`:90); token→actor binding writes the principal into events (`net/mod.rs`:414-441 → `remote.rs`:385-426).
- Absent: any ref-level allow/deny — **any valid token could write any branch**. `grep -i protect src` zero hits; the six switches in `policy.rs`:38-70 are all witness/intent/signature/quota, no refs field; roles `author|auditor|release` (`policy.rs`:16、`audit/attestation_event.rs`:266) only govern signer count, not write permission. The "gate" at `gate.rs`:1-8 judges local commits by claim-covered paths, a local write gate, not server-side branch protection.
- The only hard threshold is still fast-forward (§2.1). `--force` is not a protection-bypass switch: the network surface does not offer it, the local surface leaves a `force` event.
- Consistent with self-description, not doc drift: `docs/AUDIT-STRENGTH.md`:104 explicitly says cross-machine relies on "Bearer token + receiver recomputes BLAKE3 + fast-forward only"; `:661`, `:676` list "N independent cosigners for protected refs" under P3 not landed; `:752`'s comparison table assigns "branch protection/approval" to GitHub rather than trit-vcs. <!-- stale-ref-ok: 外部仓 trit-vcs -->
- Main-repo implication: `--source vcs`'s trust model is not built on "the other side has branch protection". At survey time any token holder could write any ref; after `#87` token lines can restrict writable refs via `allow=/deny=`, but that is an opt-in per-token ACL, not equal to full hosted branch protection/approval; gate review continues independent of the other side.

## 4. Still cannot find out (not uninvestigated, just absent there)

- **Event types** for branch delete/rename: do not exist.
- Tests for the two reconciliation paths `ref_missing` / `ref_mismatch`: do not exist.
- Ref-level server ACL, per-token writable branches: did not exist at survey time (`32cda1b9`); `#87` added `allow=/deny=` on token lines (per-role distinction still does not exist, roles only govern signer count, see §3.2/§7).
- Real cross-process concurrent publish to the same ref: the code path implies "serialized + later non-descendant rejected", but **no test starts two processes racing for the same ref** — `tests/remote_cli.rs`:341-360 pushes one in a test process, then pushes an unrelated history from another directory.

## 5. Suggested acceptance surface (for future implementation)

- `ref update`: fast-forward success and non-fast-forward rejection **already have tests in trit-vcs** (`central.rs`:679、`tests/remote_cli.rs`:341-360); drop the "concurrent CAS failure" cell per §2.1 — what it needs is not CAS. Two still missing: one publish per process racing for the same ref across processes; one test each for `ref_missing` / `ref_mismatch` (§3.1, currently zero hits). Distinct reason codes for "diverged" vs "merely behind" were added by `#87` (see §7).
- `pull --update-ref`: HEAD agrees with worktree; dirty worktree untouched. The "dirty" judgment must explicitly cover outside the sparse scope, otherwise it is §2.3's blindness treated as green.
- Sparse pull (with prefix): add the HEAD fast-forward and staged-dirty gates, or explicitly reject and state only in-scope changes were made (§2.3). The old "full checkout silently overwrites out-of-scope changes" cell is retracted per A459, no longer an acceptance item.
- Branch cleanup: squash-merged branches identifiable by PR state and safely deleted; when the other side is trit-vcs, also acknowledge that deleting a branch leaves a `ref_missing` red (§3.1), do not investigate it as tampering.
- worktree: same branch not reused; session branch names unique.
- Event log: after branch delete/rename the chain still verifies and replays — the chain side is already green (§3.1); the real acceptance item is "can the chain answer who deleted which branch and when"; it cannot today, which needs a new event kind there or separate recording on the main-repo side.

## 6. Re-computation rules

How to survey the external repo (one-off; line numbers drift with trit-vcs's own commits): shallow-clone `bfxh/trit-vcs`, record the commit with `git rev-parse HEAD`, then read. Six entry points cover §2 and §3:

- `grep -rn "fn set_ref" src/repo.rs` — §2.1's "is there CAS";
- `grep -rn "merge_base" src/central.rs src/remote.rs` — §2.1/§2.2's fast-forward gate and divergence judgment;
- `grep -rn "enum Kind" src/worktree.rs` — §2.3's "is there an un-materialized category";
- `grep -rn "\"ref_missing\"\|\"ref_unlogged\"" src/audit.rs` — §3.1's whether deletion lights red;
- `grep -rin "protect" src` — §3.2 should be zero hits; once non-zero, that conclusion is void;
- `grep -rn "TokenBinding" src/net` — §3.2's "auth exists, authorization does not".

The body of §2 and §3 in this file holds only at `32cda1b9`. If trit-vcs later changes ref writes, sparse conventions, or adds ACLs, defer to its own tests.

## 7. Follow-up status: `bfxh/trit-vcs#87` (`89b1569`)

- **Non-fast-forward reason codes split**: non-fast-forward rejection in `branch update` / `publish` / `pull` splits into `non_fast_forward_behind` (target behind current, rollback) and `non_fast_forward_diverged` (diverged from current); HTTP status stays 409, error text and remediation each give the corresponding next step. `NonFastForwardKind::Behind` / `Diverged` are decided by whether `merge_base` is the target.
- **Per-token ref ACL landed**: `serve --token-file` lines are `<token> [actor] [allow=p1,p2] [deny=p1,p2]`; patterns limited to ASCII alphanumerics and `. _ - * ?`, `*` any length, `?` single character, deny takes precedence; old tokens without `allow=`/`deny=` remain able to write any ref. Publish rejected by ACL returns 403 `ref_forbidden`, logs a `deny` audit event, writes no ref; pull read paths are not constrained by ACL. Roles (`author|auditor|release`) still only govern signer count, not ref write permission.
- **Still not done**: `pull --update-ref` (§1.1); the HEAD fast-forward / staged-dirty gates for sparse pull (§2.3); tests for cross-process concurrent publish to the same ref and for `ref_missing` / `ref_mismatch` (§4, §5); branch delete/rename events (§3.1). The main repo's `self_update --source vcs` is still not hooked up (see `docs/engineering/AUTO-UPDATE.md` §3.1).