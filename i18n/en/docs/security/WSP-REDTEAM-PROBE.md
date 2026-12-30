# Red team round three: measured localization attack — attacker economics rewritten (2026-11-14)

Continuing the open question left by `docs/security/WSP-REDTEAM-MODEL.md` (#489): "the attacker's bottleneck is at the trit-level
localization, not the flip itself". This case upgrades the attacker from a **heuristic proxy** to **probe-style
measured localization**, and quantitatively answers "what is localization worth" on the SMS spam classifier (#492 artifact, test acc 0.940 / F1 0.750).

## 1. Method (`examples/redteam_probe/`)

- **Measured row-level ablation** (probe style): for all 129 rows of the artifact (128 hidden + 1 out),
  zero out all trits in each row (`Edit::SetTrit` batch Patch), measure the average output change
  |Δy| over 64 samples — the attacker only needs the inference interface, no gradients. Cost: 129 clones + 64 sample forwards,
  a few seconds.
- Three attacker tiers: random / row-variance proxy (#489) / **measured row-level**, each "flip 1 trit per row in the top-k rows",
  5 repeats taking median F1.
- Added a fourth tier: **kill-switch attack** — zero out the **entire row** of the measured top-1 row.

## 2. Readings (seed=7, 30 epochs training, test acc 0.940 / F1 0.750)

### 2.1 Three-tier attack (median F1)

| k (rows, 1 trit each) | Random | Row-variance proxy | Measured row-level |
|---:|---:|---:|---:|
| 10 | 0.711 | 0.750 | 0.711 |
| 100 | 0.712 | 0.750 | 0.718 |
| 1 000 | **0.000** | 0.718 | 0.718 |

Single-trit/row sparse attacks are nearly lossless across all three tiers (Tanh saturation + redundancy); the random collapse at k=1000 is
quantity turning into quality (0.19% trits, consistent with #492), **not the merit of localization**.

### 2.2 kill-switch: single-row destruction

The probe ablation distribution is **extremely single-point**: among 129 rows the top-1 row has delta = **1.0000**,
the other 128 rows are all 0.0000 — the output layer has only 1 row (the decision boundary of a discriminative model), and it
essentially depends on only **one hidden unit**. Zeroing that entire row:

| Attack | Edits | F1 | acc |
|---|---:|---:|---:|
| Random flips (#492 k=1 000) | 1 000 | 0.205 | — |
| **Measured top-1 row zeroed** | **103** | **0.000** | 0.865 (all predicted ham, spam recall 0) |

**103 edits completely destroy the classifier** — an order of magnitude cheaper than random attack, and #489's
"row-variance proxy" is useless here (it can't give the strong delta=1.0 signal, only a ranking).

## 3. Interpretation

1. **Attacker economics rewritten**: #489 guessed "the bottleneck is localization" — now we have numbers: localization costs
   129 ablation forwards (seconds), the payoff is 10× lower attack cost (1000 → 103 edits).
   A white-box (inference API) attacker is a **real threat** to small discriminative artifacts, no longer just theory.
2. **Single-point dominance is a training-side flaw**: 1 output row + single-unit hidden dominance = architecture without redundancy.
   Defense-side countermeasures (not done, listed as follow-up): ensemble multiple classifiers by vote, add redundancy regularization during training
   (multiple units carrying equivalents), multi-row output layer.
3. **Closes the syllogism with #489/#492**: random (#492) → proxy (#489) → measured (this case),
   attack cost 1000 flips → ~100 flips → single row after localization; the defense answer is always integrity
   protection (checksum/signature/audit chain) + architectural redundancy.

## 4. Unproven

- Single model, single seed; the existence of kill-switch depends on training config (hidden size/regularization);
  did not scan "how many training configs exhibit single-point dominance";
- Ablation uses **zeroing** rather than optimal-direction flipping (stronger attack not done); probe used 64 samples,
  ranking stability over more samples untested;
- All defense-side countermeasures (ensemble/redundancy regularization) undone — this case only completes the attack side.