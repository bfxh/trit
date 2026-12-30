# AGENT-COORDINATION: Claim Gate and Handoff Gate

> Positioning: for people working across multiple sessions/worktrees in this repo. It answers: before changing, what justifies "these paths belong to me";
> when taking over, what justifies "this is still the previous baton's tree"; and when the two gates must refuse.
> Boundary: covers only host-side `tools/agent_verify.py`'s `--claim-gate` / `--handoff` and
> `tools/handoff.py`; does not cover cross-machine envelopes, distributed locks; four-state confirmation ledger in
> [AGENT-DELIVERY.md](AGENT-DELIVERY.md).
> Status: **working end-to-end** (claim/handoff gates 8 assertions in AF23/AF24; four-state ledger
> Rust `trit-orch delivery` 9/9; Python full repo 716/0/0).
> Capacity/concurrency coordination also see [AGENT-CAPACITY.md](AGENT-CAPACITY.md): hardware probe + cross-project lease +
> `subagent_dispatch --capacity auto|enforce` pre-provider admission. This document only covers claim and handoff.

## 1. Why These Two Gates

- 2026-11-04 measurement: in 12 worktrees, 28 holders claimed work, 6 were actually dirty, only 2 were covered by a claim;
  sampling a claim by probability, 26.7% read "registered but not changing".
- `scripts/claims_audit.py` can only **after-the-fact** reconcile (dirty worktree without an effective claim is red),
  `agent_verify.py` originally only had `--claims-file` for declaration audit; **there was no pre-claim gate at all**.
  Docs saying "claim before starting" cannot stop the next baton from directly changing someone else's paths.
- `tools/resume.py` handles "continue after supply runs out", not A→B state transfer; `HandoffPacket` /
  `handoff_gate` are only in `crates/trit-orch`, Python host has no consumer.

So both gates are wired into `agent_verify.py`'s single-entry chain, at **after preflight, before budget**:
wrong tree / paths not yours means neither budget nor checks need to be spent.

## 2. Claim Gate: `--claim-gate`

```powershell
python tools/agent_verify.py -Root . -Changed pkg/core.py -Lang python `
  --claim-gate --claim-who qoder:abc123 --claims-ledger <CLAIMS.md> `
  -Receipt .agent/last-receipt.json
```

- `--claim-who` required, form `宿主:会话id`; it and `--agent-id` (free run label) are two identities:
  the former reconciles ledger, the latter reconciles receipt. Use them separately in docs and commands.
- Only checks this `-Changed`'s paths: first convert to repo-relative (absolute path legal inside `-Root`, out of bounds is unknown),
  then call `scripts/agent_claims.py gate --json`. Ledger defaults to `_handoff/CLAIMS.md` outside host repo,
  `--claims-ledger` overrides (for fixtures/temp repos).
- Three states and refusal:

| gate reading | meaning | this gate's action |
|---|---|---|
| `true` | `who`'s effective claim fully covers all paths | allow, receipt `claim.verdict=true` |
| `false` | **someone else**'s effective claim overlaps paths | `refused by claim gate`, exit 1 |
| `unknown` | unregistered / only partial coverage / ledger unreadable | **also refused** (Unknown is not default permission) |

- Receipt `claim` section always writes `who`, `paths`, `ledger` (ledger relative path or `default`), `verdict`;
  on failure reason is one human-readable sentence, and prints claim command suggestion (including `--plan` and on overlap
  `compare` then loser release/narrow).
- Ledger is a **coordination file, not an ACL**: anyone who can write the ledger can modify it. This gate prevents "acting without reconciling",
  not malicious forgery; latter relies on receipt/evidence chain, not this lock.
- Scope convention (write side and read side must be the same rule): `claim` either gives `--paths` (repo-relative paths, each validated by
  `crates/trit-orch/src/claim/core.rs::normalize_paths` rules: empty, absolute, drive letter, `..`, `*`,
  over 256 entries or 512 bytes all refused), or explicit `--whole-repo`. **Empty `paths` can only come from `--whole-repo`**,
  meaning the whole repo; all three read points (`conflicts` / `claims_audit.covers` / `gate`) judge it as full coverage —
  previously `gate` treated it as "occupied nothing", same declaration blocked everyone on one side and nobody on the other (gate: `scripts/agent_claims.py`).

## 3. Handoff Gate: `--handoff`

```powershell
# 交班：写包（默认 .agent/handoff/<id>.json，已进 .gitignore）
python tools/handoff.py create -Root . --id h-001 --from qoder:abc123 --to zcode:def456 `
  --goal "把 doctor 第七面接到 run 前" --next-action "跑 selftest AF 组" `
  --decision "不扩 ledger 缓存" --open-question "跨机包怎么传" --out <共享路径>/h-001.json

# 接班：先验包，再干活
python tools/handoff.py gate -Root . -Packet <共享路径>/h-001.json --json
python tools/agent_verify.py -Root . -Changed pkg/core.py -Lang python `
  --handoff <共享路径>/h-001.json -Receipt .agent/last-receipt.json
```

- Packet fields strictly mirror Rust `HandoffPacket::validate`: `id`/`from`/`to`/`goal`/`base_commit`/
  `state_hash`/`next_action`/`idempotency_key` required non-empty; items in four lists
  `decisions`/`open_questions`/`claims`/`evidence` must be non-empty; `expires_at` positive integer and later than `now`. (gate: `tools/handoff.py`)
- `state_hash` = HEAD + `git status --porcelain -z --no-renames` (lines after filtering local ledgers) +
  hash of `git diff HEAD --binary` + untracked file content hashes. It proves "at handoff and receipt it is the same tree",
  **not that the tree is correct**; latter is tests/receipts' job. Over 256 MB or 20000 untracked files judged "state unprovable".
- Excluded paths: `.journal/`, `.agent/handoff/`, `.agent/delivery/`, `.agent/resume/`, `.agent/memory/`,
  `.agent/signals.jsonl`, `.agent/last-selftest.json`, `.agent/last-simchain.json`,
  `.agent/doctor-cache.json` — host ledgers are not source state inherited by the next baton.
- Three states and refusal:

| gate reading | condition | this gate's action |
|---|---|---|
| `true` | structure valid + not expired + `base_commit`/`state_hash` both match | allow |
| `unknown` | expired / base changed / state fingerprint mismatch / state unprovable | `refused by handoff`, exit 1 |
| `false` | structure invalid (missing field, empty field, bad JSON, local drive path) | also refuse |

- Expiry is **not** False: old clues may still be useful, just cannot be used as a pass. `handoff.py gate` exit codes
  0/1/2 correspond to True/Unknown/False, `--json` also gives `id`, `base_commit`, `state_hash`, `reason`.

## 4. Evidence

- `AF23a/AF23/AF23b/AF23c`: allow after claim (`claim.verdict=true`); unclaimed path refused;
  another person occupying same path refused (`false`); missing `--claim-who` refused by arg validation.
- `AF24a/AF24/AF24b/AF24c`: same tree allowed (`handoff.verdict=True`); after file change `Unknown` refused;
  bad packet `False` refused; expired packet/corrupted `base_commit` `Unknown` refused.
- Local overhead (real repo 9 dirty files, 5 runs each):
  `handoff.py gate` mean **271.0 ms** (286.7/275.4/268.5/262.9/261.5);
  `agent_claims.py gate` mean **53.3 ms** (53.1/52.5/51.7/56.2/52.9).
  Both include Python startup ~24 ms; handoff's bulk is `git diff HEAD --binary`.
  Larger dirty tree is slower, **no** cache for it — the state fingerprint itself is "recomputed every time".
- Full acceptance: `pwsh tools/selftest.ps1` (including AF23/AF24) and
  `python tools/terminology.py check` both green counts as working; this document only records fixtures already run, does not replace full suite.

## 5. Boundaries (Honest)

- Not a distributed lock, no consensus, no cross-machine sync; single-machine files + caller passes `now`.
- `state_hash` only covers what git sees under `-Root`: submodules only cover gitlink, writes outside tree not in scope;
  it is a provenance fingerprint, not anti-tamper.
- Claim gate is **opt-in**: without `--claim-gate` behavior is exactly as before. Whether to enforce when `--agent-id` exists
  is undecided; subagent spec requires gates, but the tool does not infer identity for the caller.
- Handoff gate only verifies "same tree", not "did the previous baton do it right"; `DeliveryReceipt`'s
  Sent→Delivered→Read→Acted four-state ledger is already implemented in Rust `trit-orch delivery`
  (see [AGENT-DELIVERY.md](AGENT-DELIVERY.md)), `gate` only fills `sent+delivered` when handoff gate is `True`;
  `agent_verify --handoff` still only does handoff gate, whether host wires `trit-orch delivery gate` is caller's call,
  cannot claim the single-entry chain is closed.
- Does not merge content conflicts; conflicts belong to VCS. Packets forbid local drive/UNC paths, cross-machine transfer uses `--out` to shared location. (gate: `tools/handoff.py`)

## 6. Not Implemented Yet (Next Baton Checklist)

1. ~~DeliveryReceipt four states + ledger: who read the packet when, whether they actually acted.~~
   **Implemented** Rust `trit-orch delivery` (`cargo test -p trit-orch --test delivery --test delivery_cli --test delivery_check`
   9/9); read-only `check` can give handoff gate + ledger state in one call, auto-wiring into `agent_verify --handoff` is still next baton.
2. Claim lifecycle automation: auto-claim before dispatch, auto-release after finish; currently caller does two manual steps.
3. Host-side driver for scheduling loop `plan/select/dispatch`: Rust CLI has primitives, Python has no generic loop yet;
   `tools/subagent_dispatch.py` is only a "dispatch models by role in parallel" model dispatch loop, does not consume
   `trit-orch`'s `Plan::select`, nor auto claim/release; capacity admission is already wired before provider
   (`tools/capacity_lease.py`, see [AGENT-CAPACITY.md](AGENT-CAPACITY.md)).
4. Cross-machine packet transport and signing: currently only `--out` to shared drive, no origin authentication.
5. Promote `--claim-gate` from opt-in to default (first measure compatibility cost of old fixtures/commands).