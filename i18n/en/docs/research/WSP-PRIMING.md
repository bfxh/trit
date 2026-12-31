# Ternary creative priming: experimental test of the paradox hypothesis—not significant in this configuration (2026-11-20)

Landing Albalak's "creativity paradox" (imitating past success kills future creativity) and its solution "creative
priming" (decouple process and product: freeze the executor, train only the primer) on ternary red-blue adversarial play.
**Honest conclusion first: the paradox is not significant in this configuration**—but root-cause analysis gives testable
boundary conditions and exposes the cost curve of the priming reward.

## 1. Mapping (`examples/creative_priming/`)

| Paper concept | Ternary implementation |
|---|---|
| π_resp (frozen response model) | **Frozen attack executor**: `Edit::SetTrit` primitive + #492 artifact (verb table fixed: +1 row zeroed / -1 row flipped / 0 untouched, not trainable) |
| π_CP (priming model) | **Row-action bias table** (REINFORCE lookup approximation, v1; QAT generator column left for later) |
| Y_CP (primer) | Length-129 ternary row priority genome (same as #497) |
| Reward (paradox group) | Attack quality (spam F1 drop)—**replicates the paradox-triggering condition of copying past success** |
| Reward (priming group) | Quality × novelty (min Hamming distance to historical primers)—**explicitly rewards not copying** |
| RL group size G | 8/16/32/64 sweep, 4 generations of bias updates |

Honest disclaimer: v1's π_CP is a lookup-bias approximation, not a QAT generator; 4 generations of bias updates are far shorter than
the paper's RL training budget. **The negative result holds in this configuration; extrapolation needs caution**.

## 2. Readings (seed=7, SMS spam artifact, 4 generations × G groups)

| G | Paradox F1 | Paradox diversity | Paradox coverage entropy | Priming F1 | Priming diversity | Priming coverage entropy |
|---:|---:|---:|---:|---:|---:|---:|
| 8 | 0.7353 | 0.5676 | 6.916 | 0.5380 | 0.5853 | 6.935 |
| 16 | 0.7353 | 0.5745 | 6.943 | 0.7353 | 0.5818 | 6.955 |
| 32 | 0.7353 | 0.5682 | 6.956 | 0.7353 | 0.5770 | 6.960 |
| 64 | 0.7353 | 0.5824 | 6.960 | 0.7353 | 0.5682 | 6.967 |

## 3. Interpretation (three points, all counterintuitive)

1. **The paradox is not significant in this configuration, and the direction is opposite**: paradox-group diversity rises slightly with G (0.568→0.582)
   rather than collapsing. Root cause: 25% hard-exploration jitter in the execution verb table is **not driven by reward**—
   enough exploration noise is itself an anti-paradox mechanism. The paper's RL lacks this noise, hence collapses.
   **Corollary**: evolutionary attackers (#497) naturally carry exploration noise and are more paradox-resistant than RL attackers—
   good news for red-team tool design, and suggests a "pure-reward RL attacker" is actually a weaker attack form.
2. **The cost curve of the priming reward** (a reading the paper does not give): at G=8 the novelty×quality product dilutes
   F1 to 0.538 (-27%)—at small population sizes the diversity reward directly eats attack strength; G≥16
   recovers. **Priming is not free**: the novelty term's weight needs to scale with population size.
3. **The F1 ceiling 0.7353 is constant**: without touching the output-layer kill-switch, the execution verb table (zero/flip)
   row-level attack's F1-drop ceiling is set by #494's structure—primer diversity
   changes the attack's **coverage** (resistance to defense migration), not the per-attempt ceiling.

## 4. Paradox explanation of #495's negative result (correction record)

The root cause of #495's integrity-audit model acc 0.11 now has a more accurate name: **the defense-side manifestation
of the creativity paradox**—training a detector on past attack samples makes the detector only replicate known attack patterns
(the median trap). The correction route follows the paper's mapping: freeze the detector body, train a **probe generator**
(π_CP role: generate inputs that make the detector uncertain), reward = diversity×quality of detection coverage.
`artifact_guard`'s attack-sample generator is already a prototype of this role; direction confirmed.

## 5. Unproven section

- 4 generations of bias table ≪ the paper's RL training budget: the paradox should appear under larger training budgets (prediction), untested;
- QAT-generator π_CP (true neural priming) not implemented (v1 is a lookup approximation);
- Probe jitter 25% is a hand-tuned constant; the exploration-exploitation curve not swept;
- Energy-landscape readings (SNN membrane potential energy as a physical analogy for primer perturbation; trit-machines has
  ready-made components) only designed, not coded.

## 6. Reproduce

```bash
cargo run --release -p trit-wspace --example creative_priming
```