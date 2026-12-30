# Ternary QAT: DGA domain detection and family attribution (real security dataset, 2026-11-14)

Continuing the full chain from `docs/security/WSP-SPAM-QAT.md`, switch to a **larger security dataset**: DGA (algorithmically generated domain)
detection + **family attribution**. White-hat framing: detection answers "is it malicious", attribution answers "which family"—
the latter is the input for incident response (who/what to block), and also where the multi-class evaluation component shines.

## 1. Data

`chrmor/DGA_domains_dataset` (GitHub direct link, research license, citing
Cucchiarelli et al. 2021): Netlab 360's **25 DGA families** (13,500 each) +
Alexa benign (337,398), 674,898 rows total, CSV `label,family,domain`.
Download and registration in `docs/reference/DATASETS.md` A0; stored on the data disk at `trit-data/dga/`.

## 2. Pipeline (`examples/dga_redteam/`, two files: features + main)

- Features (custom): domain **2/3-gram** FNV hashing to 2048 dims, presence=+1—domains are short with a small character
  set (`a-z0-9-.`), so presence-based ternary input fits better than spam's 3/4-gram;
- Model: QAT `TernaryDense` 2048→H→C (`Ste::Clipped`, Tanh hidden, softmax
  cross-entropy—ready-made `trit-learn` components), H/lr/epochs all CLI-tunable;
- Evaluation (new component): **`trit_learn::metrics::Confusion`** (multi-class confusion matrix +
  acc + per-class P/R/F1 + macro-F1) promoted to the publishable layer (3 unit tests),
  this PR's newly built neural evaluation component;
- Red team: attribution accuracy after bit flips (`Edit::SetTrit`).

## 3. Readings (seed=7, release single-thread)

### 3.1 Binary classification (dga vs legit, per-class 3000, hidden 64, 20 epochs)

| Item | Value |
|---|---:|
| Test (QAT and WSP artifact **identical**) | acc **0.778** / macro-F1 0.778 |
| Red team k=1 000 (0.76% trits) | acc 0.778 → **0.641** |
| Red team k=10 000 | acc **0.444** |

### 3.2 Multi-class attribution (26 classes)—both rounds fell short, recorded honestly

| Config | Result |
|---|---|
| 800/class, hidden 64, lr 1e-3, 24 epochs | acc 0.294 / macro-F1 0.243 (loss 2.90→2.73 slow decline) |
| 1 200/class, hidden 128, lr 3e-3, 60 epochs | acc **0.266** / macro-F1 0.217 (**loss rises back to 3.77, lr too large, diverges**) |

**Family attribution is a fine-grained task; the M0 single-thread QAT pipeline has neither the capacity nor the training config**
(literature on the same data: n-gram + large MLP reaches 90%+). Two negative results: lr 3e-3 diverges
at this scale; increasing per-class samples from 800→1 200 gives no improvement. Attribution needs: smaller lr + longer
training (or mini-batch/learning-rate schedule components—none built). Binary 0.778 already proves the features
and pipeline are usable.

### 3.3 Red-team interpretation (summary with #489/#492)

| Task | trits | Impact of 0.76% flips |
|---|---:|---|
| Pythia MLP chain (generative, #489) | 12.6M | cosine 0.9999 (unaffected) |
| SMS spam classifier (discriminative, #492) | 524k | F1 -73% |
| DGA detection (discriminative, this PR) | 131k | acc -14pp (k=1 000) |

**A pattern forms**: discriminative small artifacts (few parameters, decision boundary carried by a few high-scale rows) are far more fragile
to bit flips than large generative chains; the smaller the artifact, the more it needs integrity protection. All three task tiers consistently support
"ternary security artifact = checksum + signature + detect-and-refuse-to-load" as the deployment baseline.

## 4. Unproven section

- 26-class attribution did not converge (see §3.2); literature (same dataset, n-gram + large MLP) reaches 90%+,
  the gap is in capacity/training time/feature width, not the features themselves (binary 0.778 already proves the feature
  signal is usable);
- White-box targeted attacks (#489's row variance / analyze measurements) not expanded in this task;
- No f32 non-QAT comparison; detailed reading of the family confusion matrix (which families confuse with each other) only landed
  in JSON, not in the ledger.