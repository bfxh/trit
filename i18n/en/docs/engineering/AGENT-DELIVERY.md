# AGENT-DELIVERY: DeliveryReceipt Four-State Ledger for Handoff Packets (Rust)

> Positioning: fills a layer `handoff` did not cover — after a packet is handed out, who confirms receipt,
> reading, and actual action, and when. The handoff gate proves "at handoff and at receipt it is the same tree"; this ledger only proves "where this handoff packet
> has reached on the local ledger". Implementation, CLI, and tests are all on `trit-orch`'s Rust side,
> no longer maintaining a Python version of DeliveryReceipt.
>
> Status: **working end-to-end** (`cargo test -p trit-orch --test delivery --test delivery_cli --test delivery_check` 9/9).
> Full `cargo test -p trit-orch` passes. Boundary: this is a host self-reported ledger, not a cryptographic signature,
> nor an ACL.

## 1. Four States

```text
sent -> delivered -> read -> acted
```

| State | Who registers | Required | Meaning |
|---|---|---|---|
| `sent` | packet's `from` | packet file | Sender writes packet into local ledger, binding packet bytes SHA-256 |
| `delivered` | packet's `to` | `actor` is `to` | Receiver confirms packet is in hand |
| `read` | packet's `to` | same as above | Receiver confirms goal/next_action was read |
| `acted` | packet's `to` | same as above + `evidence` | Receiver confirms action taken, evidence is repo-relative text |

- Fixed order: `read` before `act`, `delivered` before `read`; skipping returns
  `ReceiptSkip`.
- Actor cannot be impersonated: `sent` only from `from`, last three only from `to`; mismatch `InputParse`.
- `acted` evidence cannot be empty, cannot carry drive/UNC paths; may write `commit:<sha>`,
  `pr:<编号>`, `receipt:<仓库相对路径>` or a verifiable sentence.
- If packet bytes for the same `packet-id` changed, `sent` refuses to continue the ledger; `verify` with packet file returns `invalid`.
- Every record has Unix second `at`; time regression refused. Ledger written by whole-file replacement, single writer.

## 2. Rust Entry Points

Library entry points in `crates/trit-orch/src/delivery.rs`:

```rust
use trit_orch::delivery::{self, DeliveryJournal};

let journal = delivery::sent(&root, &packet_path, "", at)?;
let (journal, attached) = delivery::attach(&root, &packet_path, at)?;
delivery::advance(&root, "h-001", ReceiptState::Read, "zcode:def456", "", "", at)?;
let report = delivery::verify(&root, "h-001", Some(&packet_path))?;
```

`attach` only fills `sent + delivered`, **never auto-writes `read/acted`**. `gate` combines handoff gate and
ledger entry: `True` attaches; `Unknown/False` does not write ledger. `check` is the **read-only version** of the same checks:
runs handoff gate + ledger verification, writes not one byte; `ready=true` only means "gate passed and ledger intact",
not that all four states are complete.

CLI still one JSON on stdin, one JSON on stdout:

```powershell
# 发：包由 handoff create 产生；sent 默认写 <root>/.agent/delivery/<id>.json
'{"action":"sent","root":".","packet":".agent/handoff/h-001.json","at":1000}' |
  trit-orch delivery

# 收：接收方按顺序登记；actor 必须是包里的 to
'{"action":"attach","root":".","packet":".agent/handoff/h-001.json","at":1001}' |
  trit-orch delivery
'{"action":"read","root":".","packet_id":"h-001","actor":"zcode:def456","note":"读完 goal","at":1002}' |
  trit-orch delivery
'{"action":"act","root":".","packet_id":"h-001","actor":"zcode:def456","evidence":"commit:abc123","at":1003}' |
  trit-orch delivery
# 或显式推进：state=sent/delivered/read/acted
'{"action":"advance","root":".","packet_id":"h-001","state":"Read","actor":"zcode:def456","at":1002}' |
  trit-orch delivery

# 验：status=complete / incomplete / missing / invalid；带 packet 时校验字节哈希
'{"action":"verify","root":".","packet_id":"h-001","packet":".agent/handoff/h-001.json"}' |
  trit-orch delivery

# 交接门 + 自动 sent/delivered：gate 不是 True 就不写账本
'{"action":"gate","root":".","packet":".agent/handoff/h-001.json","receiver_state_hash":"<hash>","at":0}' |
  trit-orch delivery

# 只读预检：交接门 + 账本状态，不写账本；ready 不是“四态已走完”
'{"action":"check","root":".","packet":".agent/handoff/h-001.json","receiver_state_hash":"<hash>","at":0}' |
  trit-orch delivery
```

`at=0` makes the Rust side take current Unix seconds; 0 is not treated as a real time. CLI output fields:
`ok/action/packet_id/ledger/states/journal`; `gate` additionally outputs `gate/attached/states`;
`verify` outputs `verify.status/complete/reason`; `check` outputs `check.gate/ready/receipt`.

## 3. Persistence and state_hash

- Default `.agent/delivery/<packet-id>.json`, already in `.gitignore`.
- `tools/handoff.py`'s `SKIP_UNTRACKED` explicitly skips `.agent/delivery/`:
  after registering `sent`, `handoff gate` on the same tree should still be `True`, not `Unknown` because the ledger
  adds one untracked file.
- Ledger stores only packet id, packet hash, from/to, goal, states and evidence; no full packet text, no local absolute paths.
- Ledger format marker `trit-delivery/1`; JSON fields match `DeliveryJournal`'s serde structure.

## 4. Tests

- `cargo test -p trit-orch --test delivery --test delivery_cli --test delivery_check`: **9/9**
  - `sent_then_attach_is_idempotent_and_stays_at_delivered`: sent idempotent, attach stops at
    delivered, repeated attach does not advance;
- `four_states_require_order_actor_and_acted_evidence`: skip refused, actor matched,
    acted without evidence refused, `verify=complete` after all four states;
  - `skip_and_packet_tampering_are_refused`: `act` skip refused; after packet bytes rewritten `sent`
    refuses continuation, `verify=invalid`;
  - `gate_attaches_only_when_true`: gate `Unknown` writes no ledger, `True` fills sent+delivered;
  - `check_is_read_only_and_reports_gate_plus_missing_ledger`: check writes no ledger, gate
    `Unknown` → `ready=false`, gate `True` with no ledger → `ready=true`;
  - `check_marks_tampered_packet_and_bad_ledger_as_not_ready`: packet bytes rewritten or ledger corrupted
    both give `receipt.status=invalid`, `ready=false`;
  - `cli_check_returns_gate_and_receipt_without_writing`: CLI `check` returns
    `gate/ready/receipt`, and does not persist;
  - `cli_round_trip_writes_ledger_under_root`: CLI actually writes ledger under `<root>/.agent/delivery/`,
    gate/verify read back consistently;
  - `cli_advance_uses_state_field_and_stops_without_acted_evidence`: `advance` reads
    `state` field, CLI returns 1 when `acted` evidence missing, complete after adding evidence.
- Full `cargo test -p trit-orch` passes; module budget `python scripts/module_budget.py` green.

## 5. Honest Boundaries

- **Not a signature**: anyone who can write `.agent/delivery/` can forge four states; it prevents "forgot to register / skipped order /
  impersonation / empty evidence", not a malicious host.
- **read/acted are receiver self-reports**: the tool cannot prove the other model actually read context, only that the receiver host
  registered this event in the local ledger.
- **Does not judge tree for handoff**: packet hash binds only packet bytes; whether the tree is still the handoff tree is still answered by the handoff gate's
  `base_commit + state_hash`.
- **Does not auto-advance read/acted**: `attach`/`gate` at most write delivered; read/acted go through receiver's
  explicit `advance`, avoiding mistaking "gate passed" for "read/done".
- **Host integration is caller responsibility**: Rust CLI already offers `gate` one-click ledger entry and `check` read-only precheck, but
  `agent_verify --handoff` still only does handoff gate; whether to wire `check`/`gate` in the host is the caller's call,
  this document does not claim the single-entry chain is closed.
- **Not applicable across machines**: ledger defaults to local `.agent/delivery/`; cross-machine handoff still needs the packet in a shared location,
  ledgers maintained separately.
- **Python version retired**: `tools/delivery_receipt.py` and `selftest.ps1`'s AW1–AW3 are no longer<!-- stale-ref-ok: Python 版本已退场 -->
maintained; no new Python attach path.