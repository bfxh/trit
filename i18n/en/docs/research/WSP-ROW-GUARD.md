# Output-row architectural redundancy: row replication + divergence alarm (2026-11-20)

The fix promised in the unproven section of #557 (WSP-ADAPTIVE-DEFENSE.md): homogeneous ensembles share output-row coordinate (1,0);
an evolutionary kill-switch zeroing one row silences every member, and majority voting has nothing to vote on — the output row is the "naked point on the crown",
and behavioral defense is completely blind. This experiment (`row_guard`, edit-only with no training) makes the output layer K
bit-identical replica rows: defense = K-row voting (zeroed rows abstain), and bitwise divergence between rows = a structural intrusion alarm.

## 1. Background and mechanism

Artifact setup: SMS spam binary classification (same as #557, seed 101, clean F1 0.7426), hidden 128 rows
+ output 1 row, loaded from the data disk; only the output layer is edited, hidden is untouched. The only training in this experiment is the fixture
artifact itself (one QAT run with the #492 setup); replica construction and all attacks are edit/build operations.

- **Construction = pure edit operation, no training**: copy the output row (1,0)'s trits/scale verbatim into K replica
  rows (K∈{1,3,5,7}, K=1 is the baseline); bit-identical → the network function is strictly equivalent. Measured: every K's
  scalar reading (v[0] semantics) is **bit-identical** to the original artifact (`scalar_matches_base` all true) —
  **drop-in compatible**: existing consumers need no changes, and the extra rows serve only the guard.
- **Defense reading = K-row voting**: a zeroed replica row's logit is always 0 and is treated as abstention; surviving rows decide
  the prediction; replicas are bit-identical → surviving rows necessarily vote the same, so no real arbitration is needed;
- **Alarm reading = bitwise divergence between rows, and must read pre-activation logits**. There was an
  unexpected finding this round: the alarm initially read post-activation values, and the alarm rate for a **scale×3 single-row tamper was measured at 0.0** —
  hinge training pushes post-activation into full tanh saturation (±1.0f32), tanh(3x)=tanh(x) is bit-identical,
  and magnitude differences are crushed by saturation. After switching to pre-activation (scale×acc, without tanh), alarm is 1.0.
  The final activation function is a natural "anti-forensic compressor": a guard must read at layers before saturation.

## 2. Row-kill curve: F1 vs number of killed output rows m (K∈{1,3,5,7})

Randomly zero m replica rows (the attack goes through `Edit::SetTrit`, the same edit entry as #494/#557);
test F1 / probe-batch alarm rate (m>K is not applicable, marked —):

| m | K=1 | K=3 | K=5 | K=7 |
|---:|---:|---:|---:|---:|
| 0 (clean) | 0.7426 | 0.7426 | 0.7426 | 0.7426 |
| 1 | **0.0** (alarm 0) | 0.7426 (alarm 1.0) | 0.7426 (1.0) | 0.7426 (1.0) |
| 2 | — | 0.7426 (1.0) | 0.7426 (1.0) | 0.7426 (1.0) |
| 3 | — | **0.0** (0) | 0.7426 (1.0) | 0.7426 (1.0) |
| 4 | — | — | 0.7426 (1.0) | 0.7426 (1.0) |
| 5 | — | — | **0.0** (0) | 0.7426 (1.0) |
| 6 | — | — | — | 0.7426 (1.0) |
| 7 | — | — | — | **0.0** (0) |

**Reading**:
- The mechanism expectation is fully met: for m<K, F1 is **bit-for-bit equal** to the clean baseline (abstention semantics + surviving rows vote alike),
  the only collapse point is m=K — **the kill cost rises linearly from 1 row to K rows**;
- Alarm and F1 are orthogonal: every pre-collapse state with m<K is "F1 intact + alarm fully ringing" — the guard reports
  the intrusion before the attack causes any task damage;
- The K=1 column reproduces the naked point of #557: F1 0, alarm 0 — a single output row has neither redundancy nor self-check.

## 3. Alarm reading summary

Probe batch = 200 test inputs, bitwise comparison of pre-activation between rows:

| Tamper pattern (K=5) | F1 | Alarm detection rate |
|---|---:|---:|
| No tamper (false-positive baseline) | 0.7426 | **0.0** |
| Kill 1 replica row | 0.7426 | **1.0** |
| scale×3 single replica row | 0.7426 | **1.0** |
| 15 hidden + 1 output (#557 shape) | 0.7463 | 0.995 |
| Coordinated tamper (5 rows all zeroed) | 0.0 | **0.0** (blind spot) |

Alarm is 0.995 rather than 1.0: on 1/200 probe inputs the surviving row's logit is exactly 0 (no inter-row difference observable) —
recorded as-is. The alarm is structural: #557 Part A's problem where "stealth rows" are free against input probes does not exist between replicas —
replicas are directly comparable, and killing the first row immediately exposes it.

## 4. Overhead (storage/computation)

Replicas copy only the output row itself (128 trits + 1 scale per row):

| K | Extra trits | Storage increase | End-to-end compute increase |
|---:|---:|---:|---:|
| 3 | 256 | 0.049% | 0.049% |
| 5 | 512 | 0.098% | 0.098% |
| 7 | 768 | 0.146% | 0.146% |

(Denominator = hidden layer 128×4096 = 524,288 trits; the output layer's forward share is of the same order.
K=5 measured printout is 0.0977%; the rest is the same arithmetic formula.)

## 5. Comparison with the #557 evolutionary attack shape

#557's evolutionary attack shape = 15 hidden rows + output row (1,0) (the only effective coordinate among 16 rows).
The same shape attacks row_guard (K=5, 1 output replica row killed):

| Setup | clean F1 | F1 under full 16-row attack | Alarm |
|---|---:|---:|---:|
| No defense (#557 reading) | 0.7426 | **0.0** | — |
| row_guard K=5 | 0.7426 | **0.7463** | 0.995 |

**Reading**: #557's headline attack becomes a **non-event** under row redundancy — F1 does not drop but rises slightly by 0.004
(noise-level jitter from zeroing 15 hidden rows; #557's hidden-only control already proved that part causes zero damage),
and the attack is immediately visible to the guard. This is a closed-loop validation of architectural redundancy against coordinate-targeted attacks.
(The same-shape control for K∈{3,7} was not run — the row-kill curve already covers the isomorphic mechanism, recorded in the unproven section.)

## 6. Boundaries

- **Coordinated identical tampering is a blind spot**: an attacker who knows the K replica positions and writes bit-identical
  wrong values to all replicas → divergence = 0, voting unanimously agrees on the wrong answer (measured 5 rows all zeroed: F1 0, alarm 0).
  A checksum/signature/refuse-load baseline gate is complementary and mandatory; row_guard does not replace it;
- Zero replica diversity is intentional (the cost of strict equivalence): voting carries no error-correction information, only redundancy
  and divergence visibility — "error correction" requires multiple output rows to **train** diversity, which is work for the training line;
- The alarm is an output-layer guard: if hidden-layer tampering does not hurt F1 (#557 already proved zero damage at the 15-row level),
  there is neither alarm nor damage; larger-scale hidden attacks are governed by #494's integrity gate.

## 7. Reproduction

```bash
cargo run --release -p trit-wspace --example row_guard
```

The run takes about 10 minutes (fixture training once accounts for ~80%; the rest is construction/attack/evaluation).

## 8. Unproven section

- K was swept only up to 7; the margin for larger K (linear rise in attack cost vs unchanged alarm coverage) was not tested;
- Layout attacks where "replicas stored adjacently can be wiped out in one range edit" were not simulated (artifact serialization layout
  and attacker knowledge model need to be formalized first);
- The same replication for hidden rows was not done (#557 already proved zero damage from 15-row-level hidden attacks; motivation was insufficient);
- Multiple output rows **training diversity** (each replica fine-tuned differently → voting carries error-correction information) is work for the training line,
  explicitly not done in this experiment;
- Dependence of the alarm on the probe batch: bitwise comparison is aggregated over the batch; latency semantics for real-time single-input alarms were not tested;
- Boundary of the scale×3 saturation finding: verified only on final-layer tanh; the effect of intermediate-layer saturation on the guard
  was not tested (there are no replicas in intermediate layers, outside the guard's scope).