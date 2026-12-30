# Ternary QAT training + artifact red team: full chain on a real dataset (SMS Spam, 2026-11-14)

The first complete loop of **real dataset → pure Rust training → ternary model artifact → red-team readings**.
The question it answers: "The dataset can't just be ternary (real-world data), the model itself is ternary,
missing neural parts are self-built (consistent with the training no-Python hard gate) — after training this security classifier,
what happens if an attacker rewrites the artifact?"

## 1. Pipeline (`examples/spam_redteam.rs`, 391 lines)

| Component | Implementation | Source |
|---|---|---|
| Data | UCI SMS Spam Collection (5,574 entries / 747 spam, `ham/spam<TAB>text`) | direct download link, see `docs/reference/DATASETS.md` A0 |
| Featurization (self-built) | char 3-gram/4-gram FNV hashed into 4096 dims, presence=+1 ⇒ **the input itself is ternary** (presence encoding), no pretrained embedding | this PR |
| Model | QAT ternary MLP `4096→128→1`: `TernaryDense` + `Ste::Clipped{1.0}`, Tanh/Tanh, hinge | already in `trit-learn` |
| Training loop | single-sample SGD, deterministic per-epoch shuffle, Adam(latent)+Adam(scale), **row absmean initial scale** | this PR (scale init is key, see §3) |
| Evaluation (self-built) | stratified 70/15/15 (deterministic shuffle), acc/P/R/F1 (spam=positive), confusion matrix | this PR |
| Export | quantized weights + scale → `trit-wspace` `Layer::with_scales` (bias=0) → WSP artifact, inference rule `y = scale·(t·x)` + Tanh | this PR |
| Red team | bit-flip attack (`Edit::SetTrit`+`Patch`), k ∈ {1e3, 1e4, 1e5, 5e5}, 5 repeats taking median, measure spam F1 / miss rate | connects to #489 line |

Reproduction:

```bash
curl -o smsspam.zip https://archive.ics.uci.edu/static/public/228/sms+spam+collection.zip
cargo run --release -p trit-wspace --example spam_redteam -- \
  --file <数据盘>/trit-data/sms-spam/SMSSpamCollection
```

## 2. Readings (seed=7/11, 30 epochs, single-thread release)

| Item | Value |
|---|---:|
| Train / val / test | 3,900 / 836 / 838 |
| val (epoch 30) | acc 0.9557 / F1 0.8213 |
| **QAT test** | **acc 0.9403 / F1 0.7500 (P 0.862 / R 0.664)** |
| **WSP artifact test** | **acc 0.9403 / F1 0.7500 — bit-for-bit identical to QAT** |
| Parameters (trits) | 524,416 |

Artifact export is lossless (quantized inference = QAT forward), verifying that `trit-learn`'s quantization scheme and
`trit-wspace`'s scale semantics are on the same line.

## 3. Two pitfalls along the way (useful for future training)

1. **Scale initialization decides life or death**: latent=±0.05, scale0=1 ⇒ `round(w/scale)=0`
   the whole layer quantizes to 0, the network is dead (loss stuck at 1.0, predicts majority class). Taking scale0 as
   **row absmean** (same as `Layer::from_f32`), the first epoch converges normally.
2. usize underflow in featurization `len + 1 < width` (silent wrap in release) — changed to
   `len < width`.

## 4. Red-team readings: discriminative classifier vs generative MLP chain

| k (flipped trits) | Median F1 | spam miss rate |
|---:|---:|---:|
| 0 (clean) | 0.750 | 33.6% |
| 1 000 (0.19%) | **0.205** | 25.7% |
| 10 000 | 0.249 | 7.1% |
| 100 000 | 0.249 | 2.7% |
| 500 000 (95%) | 0.238 | ~0 (all spam) |

Opposite direction from `docs/security/WSP-REDTEAM-MODEL.md` (Pythia-70M generative MLP chain, cosine still
0.9999 at k=10⁴):

- **Discriminative security classifiers are extremely fragile to bit flips**: a 0.19% trit flip drops F1 by 73%.
  Mechanism: the hinge+tanh decision boundary is carried by a few high-|scale| rows, while inputs are sparse presence
  features — flipping a few load-bearing rows suffices to shift the boundary;
- **After attack the model degrades into a "constant predictor"**: as k grows the miss rate drops monotonically to 0 (all predicted
  spam) — the attack pushes the network toward one-sided output, not fine-grained misclassification;
- **Conclusion**: if ternary artifacts are used for security discrimination (spam/phishing/malware), integrity protection is not
  optional — container checksums (FNV, detects any 1 bit) paired with signatures/audit chains, and
  "refuse to load after detection" should be the loader's default behavior.

## 5. Boundaries (unproven)

- Single dataset, single model; beyond hinge+tanh (sigmoid+BCE, multiclass softmax) not tuned;
- 30 epochs not converged to plateau (val F1 still rising); more epochs/learning-rate schedules not swept;
- White-box localization like "row-variance attack" not done on this classifier (#489 readings show white-box
  gain 2.6-5.7× at small k — this model's fragility is stronger than that; random attack is already enough);
- Features are char n-gram presence, no word order/semantic features; comparison against an f32 float baseline (same structure
  non-QAT) not done — this reading only answers "what happens when the ternary artifact is rewritten", not
  "how much ternarization itself loses" (cifar_tasks and #447 already have similar methodology).