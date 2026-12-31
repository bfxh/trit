# trit-orch

Ternary admission, dispatchable batch selection from the current snapshot, budget/context gates, side-effect ledger, progress trace, and
**path claim/lease + four-state receipt + handoff packet**.

> Current branch: `feat/orchestration-core` (not on `main`).
> Dependencies: `trit-core` + `trit-schedule` + `serde`/`thiserror`/`serde_json`.
> Does not: execute external calls (the host bridge does), hard kill, or cross-agent protocol adaptation.

---

## 1. What it solves

| Question | This crate's answer |
|---|---|
| Can this round be dispatched? | `admit`: K3 AND of dependency/authorization/resource/freshness |
| Is the claim mine? | `ClaimStore::gate`: claim as the fifth gate |
| What if context does not fit? | `compaction_gate`: Keep/Prune/Summarize; `Unknown` does not approve lossy compaction |
| Which tasks to pick? | `Plan::select`: current epoch/fresh/predecessors settled/capacity allows |
| Was the side effect sent? | `effects::Ledger`: Prepared/Sending/Sent/Confirmed/Refuted/Unknown |
| Did the other side receive it? | `DeliveryReceipt`: Sent/Delivered/Read/Acted + Rejected/Expired |
| Can the handoff be accepted? | `handoff_gate`: three-valued decision on structure/expiry/state hash |
| Is it done? | `Progress::finish_with_receipts`: undecided/unverified always rejected; settled results must recompute consistently with executor `Receipt` |

---

## 2. Quick usage

### 2.1 Claim + fifth gate

```rust
use trit_orch::{admit_with_claim, ClaimOutcome, ClaimStore, Ternary};

let mut store = ClaimStore::new();
let claim = match store
    .claim("alice", &["crates/trit-orch/src".into()], "edit", 100, 30)
    .unwrap()
{
    ClaimOutcome::Acquired(claim) => claim,
    ClaimOutcome::Contested { contenders, .. } => {
        panic!("contested by {contenders:?}");
    }
};

let claim_gate = store
    .gate(&["crates/trit-orch/src/claim.rs".into()], "alice", 101)
    .unwrap();
let gate = admit_with_claim(
    Ternary::True,
    Ternary::True,
    Ternary::True,
    Ternary::True,
    claim_gate,
);
assert_eq!(gate, Ternary::True);
```

- `paths` are repo-relative paths; directory prefixes cover subpaths.
- Expiry **does not** auto-release: `gate` returns `Unknown`, and one must claim again.
- `fencing` is monotonic; an old executor's `renew`/`release` are always rejected.

### 2.2 Four-state receipt

```rust
use trit_orch::{DeliveryReceipt, ReceiptState};

let mut receipt = DeliveryReceipt::sent("r1", "handoff:h1").unwrap();
receipt.advance(ReceiptState::Delivered).unwrap();
receipt.advance(ReceiptState::Read).unwrap();
receipt.advance(ReceiptState::Acted).unwrap();
assert!(receipt.is_acted());
```

- No skipping; repeated advance to the current state is idempotent.
- `reject(reason)` / `expire()` are terminal failures; no further advance afterwards.
- `ReceiptLedger` deduplicates by `idempotency_key`.

### 2.3 Handoff packet

```rust
use trit_orch::{HandoffPacket, handoff_gate, Ternary};

let packet = HandoffPacket {
    id: "h1".into(),
    from: "alice".into(),
    to: "bob".into(),
    goal: "finish trit-re split".into(),
    base_commit: "0725d92".into(),
    state_hash: "sha256:abc".into(),
    decisions: vec![],
    open_questions: vec![],
    claims: vec!["claim-7".into()],
    evidence: vec!["commit:0725d92".into()],
    next_action: "run gates".into(),
    idempotency_key: "handoff:h1".into(),
    expires_at: 200,
};

assert_eq!(handoff_gate(&packet, "sha256:abc", 100), Ternary::True);
assert_eq!(handoff_gate(&packet, "sha256:other", 100), Ternary::Unknown);
```

---

## 3. Host bridge CLI

`trit-orch` reads one JSON object from stdin and writes one JSON object to stdout; success always carries `"ok": true`,
failure outputs `{"ok":false,"kind":"…","error":"…"}` and exits with 1.

Coordination commands:

```bash
# 认领（首轮）
echo '{"owner":"alice","paths":["src/a.rs"],"intent":"edit","now":100,"ttl":10}' \
  | trit-orch claim

# 第五门（把返回的 store 原样带回）
echo '{"store":{…},"owner":"alice","paths":["src/a.rs"],"now":101}' \
  | trit-orch claim-gate

# 续约 / 释放
echo '{"store":{…},"id":"claim-1","owner":"alice","fencing":1,"now":101,"ttl":20}' \
  | trit-orch renew
echo '{"store":{…},"id":"claim-1","owner":"alice","fencing":2}' \
  | trit-orch release

# 四态回执：record → advance → …
echo '{"action":"record","id":"r1","key":"k1"}' | trit-orch receipt
echo '{"ledger":{…},"action":"advance","key":"k1","state":"Delivered"}' | trit-orch receipt

# 交接门
echo '{"packet":{…},"receiver_state_hash":"sha256:abc","now":100}' \
  | trit-orch handoff-gate

# 完成门：默认要求每个 decisive task 都有 executor 回执
echo '{"tasks":[…],"snapshot":{…},"rounds":[],
      "receipts":{"a":{"epoch":0,"exit":{"Completed":{"code":0}},
                     "assertions_passed":1,"assertions_failed":0}}}' \
  | trit-orch finish

# 旧快照兼容路径：显式接受无回执的 CheckReport（不用于正式完成声明）
echo '{"tasks":[…],"snapshot":{…}}' | trit-orch finish --allow-unattested

# 五门 K3 AND
echo '{"dependencies":"True","authorization":"True","resources":"True","freshness":"True","claim":"True"}' \
  | trit-orch admit-with-claim
```

- Three-valued input accepts `True/Unknown/False` or `+1/0/-1`.
- Receipt states: `sent/delivered/read/acted`.
- `store` / `ledger` are the objects returned by the previous command; the CLI does not persist itself, the host is responsible for persistence.
- `finish` is fail-closed by default: a `CheckReport` in the snapshot is only a claim; there must be an executor `Receipt` for the same task
  to recompute and pass; `--allow-unattested` is only for old-snapshot compatibility.
- Settled tasks also require `authorization == True`; `False` / `Unknown` will not be counted as complete.
- Effective `min_assertions = max(TaskSpec.policy.min_assertions, CLI 全局下限)`; old JSON
  defaults to 1, and zero assertions will not be treated as `Passed`.

---

## 4. Module map

```text
src/
  admission.rs  K3 准入 + admit_with_claim（第五门）
  claim.rs      路径认领/租约/fencing/TTL/冲突
  receipt.rs    DeliveryReceipt 四态 + ReceiptLedger + HandoffPacket
  model.rs      TaskSpec/Limits/Phase/CheckReport/Observation/Snapshot/PlanPatch
  plan.rs       Plan/PlanPatch/select
  selection.rs  选择/Counts
  budget.rs     workers/cpu/memory/tokens
  context.rs    compaction_gate（Keep/Prune/Summarize）
  effects.rs    Effect/Ledger/Recovery/dispatch_ready
  evidence.rs   执行回执 Receipt（与通讯回执不同）
  progress.rs   轮次/完成闸门
  policy.rs     Baseline/CriticalPath/Eager/LongestFirst
  shadow.rs     TraceStore/TraceStep/Replay
  status.rs     Counts/brief
  error.rs      稳定 kind
  bin/          stdin/stdout JSON 宿主桥
```

> Note: `evidence::Receipt` is an **execution receipt** (exit/assertion counts),
> while `receipt::DeliveryReceipt` is a **communication receipt** (Sent→Acted). Do not confuse the two.

---

## 5. Tests and gates

```bash
cargo test -p trit-orch
cargo clippy -p trit-orch --all-targets -- -D warnings
cargo fmt -p trit-orch -- --check

# 变异门：只跑 trit-orch 的登记项
python scripts/mutation_check.py --pkg trit-orch
```

Coordination tests (`tests/coordination.rs`, 14 entries):

- claim/renew/release, expiry reclamation, fencing, prefix conflicts, full coverage
- strict ordering/idempotence/terminal failure of the four states, ledger deduplication
- handoff packet structure/expiry/state hash
- `admit_with_claim` 243 K3 AND combinations

Mutation registry (`scripts/orch_mutants.py`) covers: expired renew, stale fence, prefix conflict,
uncovered gate, receipt skipping, Acted termination, handoff hash/expiry.

---

## 6. Boundaries

- This crate does not read the system clock; `now`/`ttl` are supplied by the caller for deterministic testing.
- The claim table is not persisted; the host persists `ClaimStore`'s serde form itself,
  and recovers with `ClaimStore::from_claims` (overlap allowed, to show Contested faithfully).
- Does not execute external side effects; `effects::Ledger` only records states, calls are executed by the host bridge.
- No cross-agent protocol; for envelope/capability negotiation see `Agent-Interop` in `agent-wiki`.

For detailed semantics see [docs/COORDINATION.md](docs/COORDINATION.md).