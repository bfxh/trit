# Model-side red team: bit-flip attack readings on real open-source models' ternary artifacts (2026-11-14)

The target is **this repo's own ternary software stack** (authorized red team, same as `docs/security/WSP-REDTEAM-STACK.md`).
This time the target is not the parser, but **the ternary-quantized open-source model artifact itself**: an attacker who can rewrite artifacts
(supply-chain poisoning / shared directory) wants to know "how many trits need flipping to break the model" and "how much stronger a smart attacker is than random".

## 1. Target and methodology

- **Target model**: `EleutherAI/pythia-70m` (GPT-NeoX architecture, F16 safetensors),
  take the 6-layer MLP chain `dense_h_to_4h`(512→2048) → `dense_4h_to_h`(2048→512),
  totaling **12 layers, 12,582,912 trits**. absmean ternarization (`Layer::from_f32`),
  f32 bias read directly.
- **Attack primitive**: the library's own edit primitives `Edit::SetTrit` + `Patch` (the attacker uses the artifact editing
  API, the same entry as normal users — also part of the threat model: edit primitives have no identity check).
- **Metrics**: cosine and relative L2 between attacked output and clean ternary output (same methodology as #447;
  input `uniform(-1,1)`, 128 groups, 10 repeats per tier taking the median). Task-level accuracy is not in
  these readings (Pythia has no classification head).
- **Reproduction**:
  ```bash
  cargo run --release -p trit-wspace --example redteam_flip -- \
    --file pythia-70m.safetensors --inputs 128 --trials 10
  ```

## 2. Readings

| k (flips) | Random attack rel-L2 | Row-variance attack rel-L2 | Gain |
|---:|---:|---:|---:|
| 1 | 6.8e-6 | 3.9e-5 | 5.7× |
| 10 | 5.2e-4 | 1.4e-3 | 2.6× |
| 100 | 1.3e-3 | 3.3e-3 | 2.6× |
| 1 000 | 4.2e-3 | 7.4e-3 | 1.8× |
| 10 000 | 1.4e-2 | 1.1e-2 | 0.8× (random overtakes) |

Every cosine is ≥ 0.9999 (0.99991 for random at k=10⁴).

## 3. Interpretation

1. **Ternary networks are unusually robust to sparse bit flips**: flipping 10k trits (0.08%) still leaves output cosine
   0.9999. The reason matches #447's quantization baseline: absmean scale dilutes damage to large-weight rows,
   sign-activation saturation swallows small perturbations; a single trit's |scale·t| contribution is tiny.
2. **The smart attacker's edge shrinks with k**: for small k (≤100), picking points by row variance beats random by 2.6-5.7×;
   for large k, random spreads across the whole network and row-level information is diluted (0.8×). To keep amplifying the edge requires
   `analyze`-level per-point measurement (cost 1 forward/trit, 12.6 million trits is infeasible) —
   **the attacker's economics lie in trit-level localization, not in the flip itself**.
3. **Implication for tamper protection**: since only k≥1000 produces measurable behavior shift (rel-L2 ~0.4%), while
   the container FNV checksum detects **any 1 bit** change 100% (`tests/wsp2.rs`
   `rejects_checksum_tamper`), and the audit hash chain breaks on replay of **any insertion/tampering** —
   tamper protection covers far more than the attack's effective surface. The remaining risk is "attacker recomputes checksums +
   rebuilds the audit chain" (requires write permission + full replay capability), see boundaries below.

## 4. Boundaries (unproven)

- Random `uniform(-1,1)` inputs, not real activations (same as #447); no task-accuracy readings
  (Pythia has no classification head; MMLU/perplexity needs a full transformer forward, beyond this crate's
  MLP-only boundary).
- "Smart attack" is a row-variance proxy, not `analyze` measured localization (cost argument in §3.2);
  gradient-level attacks (STE scorer backprop to trits) not done.
- Only the MLP chain measured; attention QKV/dense ternarization and attacks not done (QKV is a fused head,
  needs splitting by head to form a chain).
- Only Pythia-70M measured; larger models/different quantization schemes (#460's 6-layer cascade readings
  are MiniLM) not done.
- Detection and recovery: container checksums/audit chain can **detect**, but "how to recover after detection" only has
  Journal rollback (within an edit session); artifact-level backup/restore flow untested.