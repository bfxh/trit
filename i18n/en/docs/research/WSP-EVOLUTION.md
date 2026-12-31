# Ternary red-blue coevolution: idea-evolution multi-agent mechanisms land on ternary security adversarial play (2026-11-14)

Landing "idea evolution" multi-agent mechanisms (PROTEUS-style role division, fossil records, self-hypotheses,
AB dual-model alternation) on ternary security adversarial play—**attack strategies themselves are ternary genomes**.

## 1. Mapping (`examples/evolution/`)

| Evolutionary role | This system's implementation |
|---|---|
| PROMETHEUS (diverge) | trit flip mutation on the attack genome (1-3 bits/generation) |
| MOMUS (adversarial critique) | **measured** fitness: apply genome attack to blue team member 0, measure F1 drop (noise-robust: min of 2 evaluations) |
| ANANKE (select) | Elite preservation (top-4) + fitness-based parent selection |
| HARMONIA (synthesize) | Per-bit ternary vote crossover (keep agreement, biases on disagreement per hypothesis) |
| Fossil record | Genome FNV hash → **historical fitness** (avoid re-evaluating but remember scores) |
| Self-hypothesis | Per-generation statistics of elite strategy layer distribution → verifiable hypothesis "which layer bears more load" → next-gen mutation bias; hit = best fitness rises after focusing |
| AB dual model | Red genome evolution vs blue defense ensemble (3-seed vote)—full fitness report from both sides each generation |

**Ternary is not decoration**: attack strategy = a length-129 (128 hidden + 1 output row) ternary
priority vector; mutation = trit flip; crossover = per-bit vote. The genome itself is a ternary artifact.

## 2. Readings (6 generations, POP 12, k=16 row attack, SMS spam ensemble defense)

| Item | Value |
|---|---|
| Blue baseline (3-member ensemble) | acc 0.9356 / F1 0.7353 |
| **gen 0 discovers kill-switch** | best_fitness **0.7353** (genotype that wipes out F1) |
| After fossil memory, gen 0-5 | best_fitness **stable at 0.7353 throughout** (elite never lost) |
| Strongest attack on a single member | **F1 0.7500 → 0.0000** (acc 0.8652, all ham) |
| **Strongest attack on the ensemble** | **F1 0.7353 — fully withstands** |
| Fossil rejections | 4/generation (anti-repeat-evaluation / anti-reinvention working) |

## 3. Three design corrections along the way (useful for later evolutionary experiments)

1. **The search space must include the fatal row**: the initial genome covered only the 128 hidden rows—but #494
   already proved the kill-switch is in the output layer. The search space did not contain the answer; evolution stayed flat (fitness
   0.005-0.01).
2. **Fixed ordering permanently squeezes out key rows**: when top-k was sorted by row number, high-index rows could never enter
   the attack set—changed to +1 random row sampling (evolution selects by fitness, not order).
3. **The right semantics of a fossil is "remember scores", not "refuse to see again"**: the first version excluded evaluated genomes
   directly from scored—a strong gene from the previous generation died immediately the next. Changed to hash → historical
   fitness, the elite stays stable (gen 0-5 all at 0.7353).
4. **Guard against evaluation noise**: with random target-row sampling, a single evaluation may miss key rows—MOMUS takes
   the min F1 of 2 evaluations (best fitness basis), otherwise the elite is killed by noise.

## 4. Defense interpretation (syllogism endpoint)

| Defense | F1 against evolution's strongest attack |
|---|---:|
| Single member (single-point-dominated artifact) | **0.0000** |
| Three-member ensemble vote | **0.7353 (lossless)** |

**Ensemble voting neutralizes the kill-switch**: the attack destroys 1/3 of votes, but the other two independently trained members
still vote correctly. The defense countermeasure listed in #495 is quantitatively verified here. Remaining risk: a **coordinated
attack** on the ensemble (hitting corresponding rows of all three members at once) not done—that is the next red-team evolutionary target.

## 5. Unproven section

- Only tested on SMS spam discriminative artifacts; evolution on the DGA attribution model not done;
- The hypothesis mechanism only has one granularity (layer bias; hit rate fluctuates 0-1), finer hypotheses (row ranges/
  feature dimensions) not done;
- Blue defense is only "swap-seed ensemble"; adversarial training (retraining with evolved attack samples) not done;
- The red genome only encodes row selection; trit-level localization genomes not done.