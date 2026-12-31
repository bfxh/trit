# Weight-space programming: paper map and task list

> Note: the arXiv numbers/conferences/conclusions below were compiled from public literature during the research phase, **not checked online paper by paper**;
> before landing, fetch the PDFs to verify. On the code side, "implemented/gaps" follow this repo's `crates/trit-wspace/README.md`
> technology tree and `src/lib.rs` module table.

## 1. Paper map (by topic)

### 1.1 Ternary / 1-bit LLMs and quantization

| Paper | Conclusion / usable point |
|---|---|
| BitNet b1.58, arXiv:2402.17764 | Ternary weights + 8-bit activations **trained from scratch** can match f32 LLaMA; RTN direct ternarization collapses. |
| BitNet a4.8, arXiv:2411.04965 | 4-bit activations need mixed precision (outlier channels) + activation sparsity + dual branches; pure ternary is not enough. |
| TWN, arXiv:1612.01064 | Threshold `Δ≈0.7·E|w|` differs from absmean-round's 0.5 threshold; the scale multiplier is a free gain. |
| TTQ, arXiv:1605.04711 | One scale each for weights/activations; per-channel is better. |
| GPTQ, arXiv:2210.17323 | Column-wise quantization + Hessian/OBS error compensation, the strongest lever for training-free PTQ. |
| AWQ, arXiv:2306.00978 | Activation-aware salient column scaling, grid search α. |
| SmoothQuant, arXiv:2211.10438 | Migrate activation outliers to the weight side (α=0.5). |
| LLM.int8(), arXiv:2208.07339 | Outliers are systematic (~0.1% channels, ~20× magnitude) and must stay fp16. |
| BiLLM, arXiv:2402.04291 / ARB-LLM, arXiv:2402.11988 / TernaryLLM, arXiv:2310.17157 | Residual/low-rank/sparse patches are the realistic "ternary backbone + small f32" route. |
| ParetoQ, arXiv:2403.16971 | At extremely low bit-widths ternary can beat 2-bit; scale granularity/learning is key. |

### 1.2 Model editing / knowledge editing

| Paper | Conclusion / usable point |
|---|---|
| ROME, arXiv:2202.05262 | Causal tracing locates middle-layer MLP, then rank-one update; side effects only sampled. |
| MEMIT, arXiv:2210.07229 | Cross-layer least-squares batch-edits thousands of facts; still no side-effect guarantee. |
| PMET, arXiv:2308.08742 | Also solves MHSA V/O; more accurate but still least-squares. |
| AlphaEdit, arXiv:2410.02355 | Projects the update into the null space preserving knowledge, theoretically bounds old-knowledge perturbation — closest to "provable side effects". |
| WISE, arXiv:2405.14768 | ROME-like methods cannot edit lifelong; need external explicit memory; negative evidence. |
| Diff Pruning, arXiv:2010.10499 | Learns a binary diff mask (L0 + STE) changing only a few parameters — precedent for discrete sparse editing. |

### 1.3 Model merging / task arithmetic

| Paper | Conclusion / usable point |
|---|---|
| Task Arithmetic, arXiv:2212.04089 | `τ=θ_ft−θ_pre`, add/subtract/analogy; ternary leaves only sign and λ. |
| TIES-Merging, arXiv:2306.01708 | Trim small magnitudes + elect sign + disjoint merge; **trim is the main gain**. |
| DARE, arXiv:2311.03099 | Randomly drop 90–99% of Δ then rescale by `1/(1−p)`; the ternary version must fold rescaling into scale. |
| Git Re-Basin, arXiv:2209.04836 | Remove hidden-unit permutations before merging; also an attack on permutation watermarks. |
| Model Soups, arXiv:2203.05482 / Task Singular Vectors, arXiv:2412.00081 / Model Stock, arXiv:2403.19522 | Averaging-family methods degrade on ternary; only voting/scale remain. |

### 1.4 Interpretability / causality / watermarking

| Paper | Conclusion / usable point |
|---|---|
| Causal tracing (ROME) | corrupt→denoise→mediation; exact attribution possible on bounded domains. |
| Attribution Patching / AtP*, arXiv:2403.00745 | Linear-approximation gradient localization, saves forward passes on large nets. |
| Causal Scrubbing (Chan et al., 2022) | Strict hypothesis testing; this repo's Oracle exhaustion is its strong form. |
| Probing, arXiv:2102.12452 | Weight/activation probes; this repo's `probe`/`localize` already do row level. |
| Uchida et al., arXiv:1701.03077 / DeepMarks, arXiv:1901.07744 | Weight watermark + z-test; ternary can upgrade to bit-exact verification. |
| IPGuard, USENIX Sec'19 / Conferrable Adv. Examples, arXiv:1912.01805 | Behavioral fingerprint/challenge set; this repo's audit behavioral chain already has the base. |

## 2. Against this repo: done and gaps

Done (technology tree L0–L7): WSP1/2/3/4, block index, tile, Patch/Journal/rebase/audit, Oracle,
repair/propose/analyze/explain/probe/localize, merge/task/DARE, safetensors, GGUF,
CLI/MCP, learned, gradient, write lock, GPU WF32, 6-layer readings.

Key gaps:

- No bridge from **f32 fine-tune delta → ternary patch** (external HF results cannot come in).
- No **preservation-set side-effect certificate** (only measures "what changes if edited", does not prove "nothing was broken").
- TIES lacks **trim**; DARE's `1/(1−p)` is identity on sign behavior under ternary (needs documenting firmly).
- No **real activation calibration** (bias_e2e still uses uniform random input).
- Ternarization only per-row absmean; lacks per-group/GPTQ/AWQ/residual patches.
- No **watermark/fingerprint** module; neither permutation keys nor challenge-set fingerprints done.
- No **SAT/BDD behavioral equivalence proof** (a base unique to this repo, can overturn "large nets can only be sampled").
- No real transformer forward (attention/LN/GELU/residual); the 6 layers are still linear segments.
- WSP3/4 cannot be read randomly; GGUF and llama.cpp do not interoperate; MCP does not cover new commands.

## 3. Task list (ordered by value/cost)

### P0: do first (1–2 week scale)

1. **`quantize-delta`: f32 ΔW → ternary minimal patch bridge** (landed this round).
   - Read base/tuned safetensors → ternarize each → point-wise diff → keep top-k by `|ΔW|`.
   - Produce a `Patch` that goes directly through `Patch/Journal/AuditLog/rebase`; `--oracle` compares
     before/full/trim loss.
   - Value: brings external HF fine-tunes/task vectors into weight-space programming; low cost.
2. **`certify`: preservation-set side-effect certificate** (the discrete exact version of AlphaEdit).
   - Input patch + `preserve` oracle; compare sample by sample before/after, output violations.
   - On bounded domains it is **fully decidable**, not sampling; adds the "guaranteed not to break" side.
3. **TIES trim**: `task_merge --trim k / --trim-margin m`, clip by vote count/vote margin;
   `--tie keep|zero` aligns with disjoint merge.
4. **Real activation calibration** (2026-11-22 layer-0 three segments done, see
   [WSP-E2E-REAL-ACT.md](WSP-E2E-REAL-ACT.md)): random input only underestimates in the output segment
   by 1.72×; query does not underestimate, intermediate instead overestimates 10–13%.
4b. **Full 6-layer forward** (done 2026-11-22, see
   [WSP-BERT6-RESULTS.md](WSP-BERT6-RESULTS.md)): Rust 6-layer f32 aligns with PyTorch
   `rel_l2 6e-7`; ternary linear weights on real input `1.16/0.47`, random input is worse `1.55/0.31`
   — single-layer conclusions cannot extrapolate to the full model.
5. **Ternarization scale multiplier sweep / per-group scale**: `s/E|w| ∈ [0.6,1.6]` and g=64/128;
   produce readings directly on bias_e2e's `rel_l2`.

### P1: medium term

6. **GPTQ-style column-wise compensated ternarization**: H=XᵀX, Cholesky, order by diag(H) and quantize column by column.
7. **Residual low-rank/fp16 sidecar**: `R=W−s·Q` keeps rank≤4 or top-k columns; ternary backbone + small f32.
8. **Batch-edit interference matrix**: submit k edits at once, output the k×k impact and greedily reorder.
9. **Sequential-edit forgetting curve**: audit preservation rate over all historical oracles, aligned with WISE/MEMIT.
10. **Activation-level causal tracing**: corrupt all, then restore unit by unit, output per-layer restoration.
11. **Challenge-set behavioral fingerprint CLI**: `fingerprint emit|check`, landing in the audit behavioral chain.
12. **Zero-active-trit watermark**: `localize` finds no-impact positions → flip a few trits → Oracle proves behavior unchanged →
    bit-exact extraction; repetition codes/error correction.
13. **Permutation-key fingerprint + alignment attack self-test**: `align --exact` Hungarian, add `perm-attack` cases.
14. **Learned proposer upgrade**: add `|∂L/∂w|` as a feature (17th dimension) or use a 1-hidden-layer MLP.

### P2: long term / big engineering

15. **SAT/BDD behavioral equivalence proof**: encode `Net` into `trit-sat`/`trit-bdd`, prove the pre/post-edit
    difference set is empty/non-empty; a chip unique to this repo.
16. **BitNet b1.58 real-weight localization readings**: run probe/localize on official ternary weights.
17. **WSP4 block random access (WSP5)**: independent codebook per block, trading compression for random reads.
18. **llama.cpp `TYPE_TRIT` interop**: converter/upstream patch, measured loading.
19. **MCP tool completion**: tile/index/lock/learned/gguf/quantize-delta into schema.
20. **Real transformer minimal forward**: attention/LN/GELU/residual, hooked to HF weights, replacing the 6-layer linear segments.
21. **Watermark merge/prune resistance evaluation**: extraction rate after retraining, pruning, alignment.
22. **Multi-task sequential editing**: forgetting-free sequential editing protocol + rollback.
23. **Ternary distillation to real LLMs**: QAT/STE + real task metrics.
24. **Model zoo/format registry**: unified manifest for safetensors/GGUF/PyTorch state_dict.

## 4. Landed this round: P0-1 `quantize-delta`

`delta::diff_weights` + `examples/quantize_delta.rs`:

```bash
cargo run --release -p trit-wspace --example quantize_delta -- \
  --base base.safetensors --tuned tuned.safetensors --tensor dense.weight \
  --trim 0.2 --patch-out patch.json --out edited.wsp --oracle oracle.json
```

- base/tuned each ternarized by absmean; generate `SetTrit`/`SetBias` only for coordinates whose ternary value changes.
- `--trim` keeps the top ratio by `|tuned - base|`; scale keeps base.
- Outputs patch JSON and the applied WSP1; `--oracle` reports before/full/trim loss.

Real readings (all-MiniLM-L6-v2 `query` 384×384, synthetic Δ: flip every 10th element):

| Item | Value |
|---|---:|
| Ternary changes | 10,128 trits |
| trim 0.2 kept | 2,026 |
| Dropped | 8,102 |
| patch JSON | 215,381 B |
| edited WSP1 | 301,616 B |

Unproven: synthetic Δ is not a real HF fine-tune; scale does not transfer; no real task oracle matching the 384-dim output.

The rest of P0–P2 proceed item by item per the table above.