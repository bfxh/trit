# Defense sandbox trio: forecast / DDoS shield / identity lock (2026-11-14)

Connecting to the ternary QAT line and red-team line of #492-#495, filling in the **defense side** and a **forecast component**, and per user
request doing a combined ablation of "forecast / learning / evolution". Two hard boundaries on record first:

1. **No localization/de-anonymization of real people**. "Tracking attackers" lands on defense telemetry's
   campaign/botnet-family **cluster labels** (which attack campaign, what scale), not on
   specific individuals or physical locations — that requires network-layer forensics and legal process.
2. **No attack counterstrikes**. "Defeating DDoS" is implemented as **disrupting the attack** (Absorb/filter/budget),
   never hitting back. P=NP clarification: there is no paper "OpenAI infinitely approaches P=NP"; P vs NP is
   an open problem. What this repo does is an **engineering-limit experiment** of heuristic search, not a complexity breakthrough.

## 1. Forecast component (`trit_learn::forecast`, publishable layer)

`SMA` (rolling mean) / `Ewma` (online EWMA) / `Holt` (level+trend, O(1) streaming)
plus `mae`/`rmse`/`mape`. 4 unit tests (window prefix, step tracking, linear trend extrapolation,
metric zero point/skipping zero truth). Serves the DDoS shield's adaptive budget.

## 2. DDoS shield (`examples/ddos_shield/`) — three-component ablation sandbox

> Status: **component** (`docs/positioning/STATUS.md` §2 policy, judge script `scripts/model_status.py`).
> The table below is ablation readings on **synthetic traffic**, not a capability claim that "this repo can withstand real DDoS": real protocol stacks
> (SYN / application layer), real CDN logs, and attackers who adapt to your defense are all outside the readings (see §5 unproven).
> To use it for production decisions, first reproduce on real datasets.

All traffic synthesized in this repo (zero network I/O). Three botnet campaigns (high-speed flood / slow retry /
bot rotation) **mutate** over time, normal traffic has a daily cycle. Three-tier defense ablation (248 windows,
200 normal / 48 attack):

| Defense | Attack blocked | Normal falsely killed (transparency) |
|---|---:|---:|
| Static threshold 6.0 | 44/48 | **0** |
| Static + Holt forecast adaptive budget | 27/48 | **0** |
| + QAT learned classifier | 6/48 | 10 (0.05) |

**Interpretation (the value of an ablation matrix is not worshipping combinations)**:
- Static thresholds are most effective against **known** high-intensity patterns (zero false kills);
- Forecast adaptation's payoff is **resisting threshold probing** and handling traffic baseline drift (this synthetic sequence has a stable
  baseline, so gains don't show — recorded honestly);
- Learning component v1 lacks features/training (6 attack blocked + 10 false kills); cold-start period and training
  budget are the main causes — listed as follow-up, not hidden.
- **Campaign attribution**: single-chain clustering of source fingerprint hashes of blocked windows → campaign labels +
  scale (the telemetry foundation for preventing repeat poisoning).

## 3. Identity lock (`examples/identity_lock/`) — filling the checksum blind spot

Behavioral fingerprint = output sign vector on 50 fixed probes (anchored at release). Three deployment instances:

| Instance | Fingerprint drift | Locked | Backdoor probe hits |
|---|---:|---|---:|
| Faithful copy | 0.0000 | No | 0 |
| **True backdoor** (30% of output-layer trits inverted, bytes valid + checksum recomputed) | 0.1600 | **Yes** | 2 |
| Hallucinated copy (30% rows randomly perturbed) | 0.1600 | **Yes** | 2 |

- **Zero false kills on the faithful copy**; both swap classes (backdoor/hallucination) are caught by the **behavioral fingerprint** —
  exactly the empirical proof of #495's course correction: byte integrity belongs to checksums, **behavior integrity belongs to probe
  fingerprints**, complementary not redundant;
- "Dud poisoning" (hitting non-load-bearing rows, behaviorally equivalent) does not trigger the lock — **semantically correct**:
  defense is only responsible for behavior changes;
- Action after locking: rollback from baseline (bit-for-bit verification ✓) + audit record (`AuditLog` same
  hash chain, connects to #495).

## 4. Reproduction

```bash
cargo test -p trit-learn          # forecast 4 条
cargo run --release -p trit-wspace --example ddos_shield
cargo run --release -p trit-wspace --example identity_lock
```

## 5. Unproven

- All traffic synthetic: generalization to real PCAP/CDN logs unproven;
- Learned classifier v1 is weak (64-dim one-hot features, 60-window cold start, small training) —
  the ablation matrix exposes it honestly; improvement directions are streaming incremental training and more features;
- The behavioral fingerprint's probe set is fixed — adaptive probes (adversarial probe enumeration) not done;
- Real DDoS protocol stacks (SYN/application layer) not modeled, only aggregate windows.