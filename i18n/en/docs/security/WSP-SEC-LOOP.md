# Ternary AI security line: semantic red team + integrity audit model (negative results and course correction, 2026-11-14)

This round welds the security line to the ternary ML line: attacking the **semantic layer** of ternary software (last round #489 only hit the
format layer), and attempting to train an integrity-audit classifier for "model vulnerability mining". Outputs: semantic invariants held 5/5,
plus **negative results and a course correction** for the integrity audit model.

## 1. Semantic-layer red team (`tests/redteam_semantics.rs`, 5/5 held)

The attacker holds legitimate tools and full write permission, targeting semantic invariants:

| Attack | Invariant | Result |
|---|---|---|
| "valid prefix + out-of-bounds tail" patch | Network bit-for-bit unchanged after failure (transaction atomicity) | ✅ held |
| apply→undo→apply→undo loop + scale/swap/negate | Rollback bit-for-bit identical (incl. f32 freedom) | ✅ held |
| Tamper with a log entry's patch field (`"to":"0"`→`"-"`) | `verify_chain` breaks | ✅ held |
| Program with unsatisfied require-after | Whole rollback bit-for-bit unchanged | ✅ held |
| Replay the same log twice | Artifact bit-for-bit identical (replay determinism) | ✅ held |

**Conclusion**: the edit/audit semantic layer is solid (validate-then-apply two-phase + hash chain covering
patch content). Design boundary (not a vulnerability): FNV is unkeyed + `recompute_chain` is pub;
a write-permission attacker can "whitewash" forged history — the audit chain provides **integrity**, not **authenticity** (no signing
anchor); supply-chain threats need external anchoring.

## 2. Integrity audit model (`examples/artifact_guard/`) — negative result

Design: valid WSP2 artifact × 8 attack modes (trit flip / multi-site flip / scale tampering / structure bits /
bulk zeroing / **content swap** / padding injection / bit shift, all with **checksums recomputed** to remove trivial signals) +
valid samples, byte 4-gram hash features → QAT MLP 2048→64→9.

| Reading | Value |
|---|---:|
| Seen attacks, multiclass (9 classes) | acc 0.115 ❌ |
| Seen attacks, binary (valid vs attack) | acc 0.782, attack recall 0.870, **false positive 0.833** ❌ |
| Unseen attack (bit shift, holdout) generalization | recall 0.627, false positive 0 |

**Root cause of the negative result (more valuable than the numbers themselves)**:

- **Byte-level features add nothing for "detecting artifact tampering"**. The FNV checksum already covers byte integrity at 100% detection
  with zero false positives; a statistical model given the same information (bytes) cannot beat an exact
  checksum, only introduce false positives (this round measured 83% false positives).
- The attack-sample generator itself is a **successful component** (9 modes, free labels, unbounded generation)
  — the mistake was feeding its output to a model meant to "replace the checksum".

## 3. Course correction: the right battlefield for model defense is **behavioral fingerprints**

The checksum's true blind spot is "**content swap with recomputed checksum**": bytes fully valid, checksum correct,
but the model has been swapped (backdoor/degraded model). Byte features have no signal here (content is valid); defense must
look at **behavior**:

- **Model identity recognition**: on load run a fixed set of behavioral probes (known inputs → output
  fingerprint at release time), reject if statistical distance exceeds threshold — this can be trained with the repo's QAT pipeline (input = probe response
  features, output = identity/poisoned binary classification), a natural extension of the `Oracle`/`probe` primitives;
- **Backdoor trigger detection**: for classifier artifacts, use differentiated probe inputs to scan "abnormally sensitive directions"
  (#494's kill-switch localization is the weaponized version — defenders use it in reverse for checkups).

These two are **not done**, listed as follow-up for this line; this round delivers the negative result, root cause, and corrected route.

## 4. Reproduction

```bash
cargo test -p trit-wspace --test redteam
cargo run --release -p trit-wspace --example artifact_guard
```