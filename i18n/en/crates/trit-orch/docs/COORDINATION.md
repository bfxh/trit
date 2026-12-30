# Coordination semantics: claim, receipt, handoff

> This document defines `trit-orch`'s runtime coordination surface:
> **who has write authority (claim) → did the other side receive it (receipt) → can the next session take over (handoff)**.
> Code: `src/claim.rs`, `src/receipt.rs`, `src/admission.rs`.

---

## 1. Why this layer is needed

A scheduler can order "who runs next", but cannot answer:

- Is this path currently occupied by another session?
- If an old executor resurrects, will it overwrite a new write?
- After a message is sent, is the other side "not received", "not read", or "not acted"?
- When a handoff packet is expired or its state hash mismatches, should it be executed?

A DAG cannot answer these. So three primitives are needed: claim, receipt, and handoff.

---

## 2. Claim / Lease

### 2.1 Data structure

```rust
pub struct Claim {
    pub id: String,
    pub owner: String,
    pub paths: Vec<String>,   // 仓库相对路径；目录前缀覆盖子路径
    pub intent: String,       // 要做什么，便于冲突判断
    pub fencing: u64,         // 单调递增，防旧写者
    pub acquired_at: u64,
    pub expires_at: u64,
}
```

Time is supplied by the caller (`now`/`ttl`); the module does not read the system clock.

### 2.2 States

| State | Meaning |
|---|---|
| `Free` | No claim |
| `Held` | An active claim exists |
| `Contested` | Multiple active owners appear in recovered data (normal acquire cannot produce this) |
| `Expired` | A claim exists but has expired; **not equal to Free** |

`state_of(id, now)` looks at a single claim; `state_of_paths(paths, now)` looks at a set of paths.

### 2.3 Claim outcome

```rust
pub enum ClaimOutcome {
    Acquired(Claim),
    Contested { contenders: Vec<String>, paths: Vec<String> },
}
```

- Overlap with another owner's active claim ⇒ `Contested`, **no write**.
- Overlap with one's own active claim ⇒ merge into one entry, `fencing` increments.
- Expired claims do not block new claims; a new claim gets a higher `fencing`.

### 2.4 Path rules

- Repo-relative paths; backslashes normalized to `/`.
- Reject empty paths, absolute paths, drive letters/colons, `..`, `*`, empty segments.
- Directory prefixes cover subpaths: `src` covers `src/a.rs`.
- Prefixes respect `/` boundaries: `src/a` does not cover `src/ab`.
- At most `MAX_CLAIM_PATHS = 256` entries per operation; max length 512 per entry.

### 2.5 fencing

- Every successful claim/renew increments `fencing`.
- `renew`/`release` must carry the current `fencing`; an old fence returns `StaleFence`.
- Even if an old session "resurrects", it cannot commit with an old fence.

### 2.6 TTL and expiration

- `ttl` must be > 0; `now + ttl` overflow is rejected.
- After expiry, `renew` returns `ClaimExpired`; **cannot resurrect**.
- After expiry, `release` is still allowed (for cleanup).
- To write after expiry, one must `claim` again and get a new fence.

### 2.7 Claim gate (the fifth gate)

```rust
pub fn gate(&self, paths: &[String], owner: &str, now: u64) -> Result<Ternary, Error>
```

| Result | Condition |
|---|---|
| `True` | All requested paths are **fully covered** by `owner`'s active claims |
| `False` | Any requested path is **overlapped** by another owner's active claim |
| `Unknown` | Unclaimed, expired, or only partially covered |

Rules:

- **False dominates Unknown**: scan other owners' active claims first; any conflict immediately gives False.
- One's own narrow claim cannot cover a parent path: holding `src/a.rs`, requesting `src` gives `Unknown`.
- Unclaimed is not `True`: an explicit claim is required; "nobody by default" is not allowed.

### 2.8 Admission integration

```rust
let claim = store.gate(paths, owner, now)?;
let gate = admit_with_claim(dependencies, authorization, resources, freshness, claim);
```

`admit_with_claim` is just the four-gate K3 AND combined with `claim` by K3 AND:

```
dependencies & authorization & resources & freshness & claim
```

Any `False` ⇒ `False`; no `False` but some `Unknown` ⇒ `Unknown`; all `True` ⇒ `True`.

---

## 3. DeliveryReceipt

> Note: `evidence::Receipt` is an execution receipt (exit/assertion counts),
> while `receipt::DeliveryReceipt` is a communication receipt. Do not confuse the two.

### 3.1 Four states

```
Sent -> Delivered -> Read -> Acted
```

| State | Meaning | Evidence |
|---|---|---|
| `Sent` | Sent | Send log |
| `Delivered` | Received by the other process | Transport-layer ack |
| `Read` | Read by the other side | Read event |
| `Acted` | The other side acted on it | Associated write/PR/gate |

- No skipping; `Sent -> Read` gives `ReceiptSkip`.
- Repeating a transition to the current state is idempotent (at-least-once).
- Only `Acted` allows saying "the other side did as asked".

### 3.2 Terminal failure

| failure | Meaning |
|---|---|
| `Rejected` | Explicitly rejected by the other side; `reason` retains the cause |
| `Expired` | Timed out/expired |

- After failure, the four-state progression can no longer advance (`ReceiptFailed`).
- An already-`Acted` receipt cannot be rejected/expired (`ReceiptAlreadyActed`).
- Repeated reject/expire is idempotent.

### 3.3 Deduplication

`ReceiptLedger` deduplicates by `idempotency_key`:

- Repeated `record` for the same key returns the existing entry without overwriting the id.
- Repeated `advance` to the current state is idempotent.
- Unknown key returns `ReceiptNotFound`.

---

## 4. HandoffPacket

### 4.1 Fields

```rust
pub struct HandoffPacket {
    pub id: String,
    pub from: String,
    pub to: String,
    pub goal: String,
    pub base_commit: String,
    pub state_hash: String,
    pub decisions: Vec<String>,
    pub open_questions: Vec<String>,
    pub claims: Vec<String>,
    pub evidence: Vec<String>,
    pub next_action: String,
    pub idempotency_key: String,
    pub expires_at: u64,
}
```

Required non-empty: `id/from/to/goal/base_commit/state_hash/next_action/idempotency_key`.
Every item in the lists must also be non-blank.

### 4.2 Handoff gate

```rust
pub fn handoff_gate(packet: &HandoffPacket, receiver_state_hash: &str, now: u64) -> Ternary
```

| Result | Condition | Action |
|---|---|---|
| `True` | Structurally valid, unexpired, state hash matches | Accept |
| `Unknown` | Expired, or state hash mismatches | Reconcile/re-collect evidence first |
| `False` | Structurally invalid (empty fields etc.) | Reject |

> Expiration is not `False`: old clues may still be useful, so it is `Unknown`.
> Structural invalidity is `False`.

---

## 5. Persistence and recovery

- `ClaimStore`/`ReceiptLedger` both derive `Serialize/Deserialize`; the host persists them itself.
- Recover claims with `ClaimStore::from_claims(Vec<Claim>)`:
  - Overlap is allowed (recovered data may already be `Contested`) so it can be shown faithfully.
  - Reject empty id/owner, invalid paths, duplicate ids, `expires_at <= acquired_at`.
  - `next_fencing = max(fencing)`; the next claim continues incrementing.
- After recovery, run `gate`/`state_of_paths` first; do not assume "no conflict".

---

## 6. Security boundaries

- The claim table is **authority**, not advice: if `gate` does not pass, writing is not allowed.
- Across sessions one can only propose; execution happens only after the target accepts (protocol layer, not in this crate).
- Irreversible actions (deletion, force push, release) require human confirmation + snapshots.
- Do not trust external input: path/owner/intent all have length/character/range limits.
- Do not put secrets into `intent`/`payload`; use references.

---

## 7. Tests and mutation

Tests: `tests/coordination.rs` (14 entries)

- claim/renew/release, expiry reclamation, fencing, prefix conflicts, full coverage
- strict ordering/idempotence/terminal failure of the four states, ledger deduplication
- handoff packet structure/expiry/state hash
- `admit_with_claim` 243 K3 AND combinations

Mutation: `scripts/orch_mutants.py` adds 9 entries, covering:

- expired renew, stale fence
- prefix conflict, uncovered gate
- receipt skipping, Acted termination
- handoff hash/expiry

How to run:

```bash
python scripts/mutation_check.py --pkg trit-orch
```

---

## 8. Non-goals

- No distributed locks/consensus; single-machine memory + host persistence.
- No hard kill; the execution layer uses checkpoints/cooperative cancellation.
- No cross-agent envelope; see `agent-wiki/Agent-Interop`.
- No file-content conflict merging; that is the job of VCS/CRDT.