# Data cleaning × ternary: direction assessment, main-line choice, and foundation gaps (2026-11-11)

> Plan and research, not results; after implementation rewrite progress using the four status words of STATUS.md.
> **2026-11-11 update: C1 + B (M0 scope) delivered** — `crates/trit-clean`: rule DSL + ternary evaluation (SQLite cross-check)
> + exact completion count / minimal repair count (cross-checked with brute-force enumeration); C2b: BDD×DPLL cross-validation, sampling over limit (explicitly marked),
> UNIQUE automatic candidate scope; C3: three-way decision gate (cost matrix / threshold / reason codes / threshold sweep). WMC is still future work.
> Positioning: use ternary/three-valued logic for **explainable, recomputable** data cleaning, not "train another model to guess values".

## 0. Conclusions (judgment first)

What is truly unique about ternary in data cleaning is not "saving one bit of storage", but that **three-valued semantics itself is the representation of "unknown/contradiction/pending"**:
SQL `NULL`, missing values, multi-source conflicts, pending human review — every step of cleaning is a three-valued judgment.
Sorted by "uniqueness × reuse of existing foundation", two main lines are chosen:

1. **Ternary constraint checking + exact repair counting** (`trit-clean`): compile business rules into ternary circuits/CNF,
   use the repo's existing counting (`trit-count`'s #SAT/BDD) to compute "how many minimal repairs this row has, how thoroughly broken it is",
   yielding an **explainable cleanliness score** instead of a model's confidence.
2. **Three-way decision action gate** (accept / reject / defer): Yao's three-way decisions (TAO: trisecting–acting–outcome)
   map exactly to three-valued output; `defer` is not a failure, it explicitly hands "insufficient evidence" to a human queue.

Other directions (Belnap four-valued multi-source merge, ternary dedup, missing-value imputation, ternary rule mining) are queued as needed, see §1.

## 1. Direction list (nine paths for ternary in data cleaning)

| # | Direction | Ternary uniqueness | Existing foundation | Criterion (recomputable) | Priority |
|---|---|---|---|---|---|
| A | **Ternary constraint checking** (CHECK/FK/UNIQUE/NULL propagation) | `bool3` bit-plane batch evaluation; UNKNOWN is a first-class citizen, not padded to 0 | `trit-core`'s bool3; bit-plane ALU | cross-check against SQLite/Postgres three-valued semantics item by item (NULL propagation consistent) | **P0** |
| B | **Exact repair counting / cleanliness score** | "0/1/n minimal repairs for the same row" is a counting problem, not a probabilistic guess | `trit-count`: #SAT, BDD counting, `crosscheck`; `trit-sat` counterexamples | small scale cross-checked with brute force; large scale BDD×DPLL cross-validation | **P0** |
| C | **Three-way decision action gate** (accept/reject/to human) | three-valued output naturally maps to three actions; thresholds can be computed from a cost matrix | none (needs new code); mature literature (3WD/TAO) | human-workload–accuracy curve from threshold sweep, against a binary baseline | **P0** |
| D | **Belnap four-valued multi-source merge** (true/false/contradiction/unknown) | four values add a "contradiction" level over three, exactly the shape of multi-source conflict | `trit-belnap` bilattice operators built (2026-11-11: consensus/gullibility/conjugation/merge) | cross-check against consistent query answering (CQA) semantics | P1 |
| E | **Ternary fingerprint dedup** (near-duplicate photos/text) | `{-1,0,+1}` signature + popcount kernel; ternary generalization of SimHash | `trit-dot` (mask/tryte kernels), `trit-ops` | precision/recall cross-check against MinHash/SimHash | P1 |
| F | **Missing-value imputation** (missing=unknown, do not fill the mean) | rough-set positive/boundary/negative regions ↔ three-way clustering/attribute reduction | none; `trit-learn` has regression foundation | imputation error cross-check against MICE/KNN (same holdout set) | P2 |
| G | **Ternary rule mining** (association rules on imperfect data) | Łukasiewicz t-norm for confidence; missing columns do not drop the whole row | `trit-mv` built (2026-11-11: Łukasiewicz chain + 4 t-norms + residuum) | consistent with Apriori on complete data; recall improves on incomplete data | P2 |
| H | **Data contract compiler** (rules→ternary IR→circuit) | compile business rules into countable circuits; links with A/B | none; prerequisite is the `trit-ir` pass framework | semantic equivalence before/after compilation (truth-table enumeration) | P2 |
| I | **Text/log cleaning** (ternary pattern matching) | `trit-re`'s YARA subset + ternary matching | `trit-re` | cross-check against regex/YARA | P3 |

**Why do A+B+C first**: all three share one data flow (rules → ternary evaluation → counting → three-way action),
most of the foundation already exists (bool3, #SAT, BDD, counterexample generation), and **the criteria are the strongest** (can cross-check SQL semantics and exhaustive counting).

## 2. Main line `trit-clean`: architecture and differentiation

```
规则 DSL（JSON/文本） ──编译──▶ 三值电路 / CNF
                                   │
                         bool3 批量求值（A）
                                   │
                    精确计数：#SAT/BDD（B，trit-count）
                                   │
             清洁度分数（每行/每列/每档案）+ 最小修复集
                                   │
                 三支决策门（C）：accept / reject / defer
                                   │
                    审计解释：哪条规则、哪种修复（provenance 方向）
```

**Differentiation** (relative to HoloClean/NADEEF-style and LLM cleaning):

- **Deterministic**: same input, same reading; scores come from model counting, not sampling.
- **Explainable**: can point out "which rule is violated, how many minimal repairs exist, why defer".
- **Recomputable**: criteria are cross-checks (SQL three-valued semantics, exhaustive counting), not "looks cleaner".
- **Three-valued semantics aligned with the SQL standard**: `NULL` propagation cross-checked item by item against SQLite/Postgres — the prerequisite for trusting cleaning results.

**Reusable assets**: `trit-count` (DPLL counting + BDD + cross-validation), `trit-bdd` (equivalence/counting/counterexamples),
`trit-sat` (minimal counterexample), `trit-belnap` (four-valued semantics), `trit-dot` (signature kernels).
Also an unmerged branch `feat/exact-propagation-perf` (ternary topology two-pass BFS propagation + pass/undecided/negation verification certificates),
direct fuel for A/B — **decide before starting: merge or rewrite** (branch has no merge evidence, needs author confirmation).

## 3. Foundation gaps ("what is still not done")

Sorted by "necessity to the cleaning main line"; each item states what is missing, prerequisites, and acceptance criteria.

| Layer | What is missing | Why it blocks cleaning | Acceptance criteria |
|---|---|---|---|
| counting/reasoning | **weighted model counting (WMC)**: currently only #SAT (counting), no weighted sum | the "probabilistic version" of cleanliness (weighted by source credibility/repair cost) needs WMC | small scale matches exhaustive weighted sum; bitwise identical to #SAT when weights=1 |
| counting/reasoning | CDCL and preprocessing (BVE/BCE), MaxSAT | DPLL counting gets slow at medium scale; MaxSAT is the direct solver for "minimum number of edits" | consistent with DPLL counting on standard sets, timeout rate drops |
| algebra | ~~`trit-mv`~~ **built (2026-11-11)**: Łukasiewicz chain + 4 t-norms + residuum | G's prerequisite removed; D's lattice-theory convention available | chain-axiom enumeration + `trit-core` Kleene cross-check |
| algebra | ~~`trit-belnap` operator surface~~ **built (2026-11-11)**: bilattice + consensus/gullibility/conjugation/merge; **multi-source merge wired into `trit-clean::merge` (2026-12-24)**: Truth (`merge_truth`) / Knowledge (`merge_knowledge`) two strategies, candidate value ordering, per-cell four-valued audit, conflict/undecided cells become SQL NULL feeding `evaluate`/`gate` | D's "merge strategy integration" is done (`cargo test -p trit-clean --test merge_strategy` 9 passed); WMC/source-credibility weighting is still future work | bilattice axiom enumeration + known order relations + pairwise cross-check with `trit-belnap` / three-way gate linkage |
| IR | ~~`trit-ir` pass framework~~ **built (2026-11-11)**: DAG + constant folding/simplification/CSE + dual-oracle verification | data-contract compiler (H)'s prerequisite removed; remaining is the "rules→IR" compiler frontend | each pass verified with `trit-sat`+`trit-bdd` (`trit-count` can be a third oracle) |
| numerics | ~~`trit-num`~~ **built (2026-11-12)**: compensated summation / Welford / OLS+ridge regression / median / mean·median·linear interpolation | F's key pieces available (F's "three-way clustering/rough sets" still future work) | exact line recovery + f64 vs f32 same-problem cross-check + mutation 7/7 |
| storage | `trit-export` (quantization container); `trit-vault` (privacy, project approved) | archiving/export of cleaning results | bitwise consistent with `trit-codec` packing |
| runtime | ~~mmap and SIMD abstraction~~ **built (2026-11-12)**: `trit-mmap` read-only mapping + `trit-simd` popcount/Hamming runtime dispatch (AVX512/POPCNT/NEON/scalar); **async still missing** | foundation for large-file throughput and fingerprint dedup (E) available | byte-by-byte cross-check + full-length scalar-reference cross-check + mutation 6/6 |
| observability | no tracing/metrics/error-classification crate | cleaning tasks must explain "where it is slow / why defer" | every defer carries a structured reason code |
| toolchain | no batch format conversion/built-in storage pipeline (privacy tasks need it); no cleaning CLI | deployment form | see the criteria in PRIVACY-PLAN §3.6 |
| corpus | no "data-cleaning cross-check corpus" (generator + small exhaustive set) | criteria need standard input | generator reproducible (fixed seed), small scale exhaustible |

**Conclusion**: the cleaning main line does not need to wait for all foundation pieces; A/B/C only depend on existing bool3 + #SAT + BDD.
WMC and the `trit-mv`/`trit-belnap` operator surface are P1's "second step", `trit-ir` is P2.

## 4. Milestones (later tasks, with criteria)

| Stage | Deliverable | Criteria |
|---|---|---|
| C0 | this document (direction assessment + criteria) | review passed; main line and trade-offs fixed |
| C1 | ~~`trit-clean` M0: rule DSL + bool3 batch evaluation~~ **delivered (2026-11-11)** | SQLite cross-check 6 comparison operators × 5 values + TEXT + NOT NULL + CHECK/UNKNOWN + UNIQUE/NULL; `cargo test -p trit-clean` 34 items |
| C2 | ~~M1: minimal repair counting + cleanliness score~~ **delivered (M0 scope, 2026-11-11)** | consistent with brute force case by case (no solution/two edits/three-row unique conflict); limits (120 variables, 10 candidate cells) over limit gives structured error |
| C2b | ~~BDD×DPLL cross-validation + sampling over limit + UNIQUE automatic scope~~ **delivered (2026-11-11)** | `crosscheck` consistent case by case (inconsistency ⇒ structured error; over 200k nodes marked "unverified"); sampling reproducible with same seed and CI95 covers truth; `minimal_repairs_auto` gives depth 1, count 2 for three-row UNIQUE conflict |
| C3 | ~~M2: three-way decision gate (cost matrix + threshold sweep)~~ **delivered (2026-11-11)** | `gate` gives per-row action + structured reason code (6 kinds); cost-matrix tie defaults to defer (tolerance 1e-12); `scan_confidence` three-action counts monotonically non-increasing with threshold, gives expected total cost; 55 tests, mutation 16/16 |
| C4 | M3: Belnap four-valued merge (first complete operator surface) | cross-check against CQA semantics |
| C5 | optional: dedup/imputation/rule mining | their respective cross-check baselines (§1 table) |

Red lines: do not treat LLM guesses as cleaning conclusions; if it cannot compute, fail loudly, never silently degrade; cleaning corpus contains no real personal data.

**C1/B measured convention** (2026-11-11): `cargo test -p trit-clean` = 22 unit + 6 SQLite cross-check + 5 brute-force cross-check + 1 doctest;
`python scripts/mutation_check.py --pkg trit-clean` = 8/8 caught, 0 survived.
**C2b measured convention** (2026-11-11): 45 tests (30 unit + 3 BDD cross + 6 SQLite + 5 brute force + 1 doctest);
mutation 12/12 caught; sampling 20,000 times at known 0.2 proportion has point-estimate error <0.02, CI95 covers truth.
**C3 measured convention** (2026-11-11): 55 tests; mutation 16/16; three-way gate under default cost p=1/0.95→accept,
p=0.9 (theoretical tie)→defer, p=0.1/0→reject; threshold sweep accept count monotonically non-increasing with confidence threshold.

## 5. Papers and references

- **Relational Data Cleaning Meets Artificial Intelligence: A Survey** (2025) — panorama of error detection/repair/imputation.
  [Springer](https://link.springer.com/article/10.1007/s41019-024-00266-7)
- **A Survey of LLM × DATA** (Tsinghua, 2025) — current state and boundaries of LLM in data management. [PDF](https://dbgroup.cs.tsinghua.edu.cn/ligl/papers/DataAI-2025.pdf)
- **Database Repairs and Consistent Query Answering** (ACM 2019) — semantic foundation of minimal repairs and CQA. [ACM](https://dl.acm.org/doi/10.1145/3294052.3322190)
- **Provenance Semirings** (Green et al., PODS'07) — semiring framework for "why this datum is cleaned". [PDF](https://web.cs.ucdavis.edu/~green/papers/pods07.pdf)
- **Model Counting and Sampling via Semiring Extensions** (AAAI 2024) — counting and sampling unified into semiring extensions. [AAAI](https://ojs.aaai.org/index.php/AAAI/article/view/30022/31797)
- **Three-way decisions (3WD/TAO)**: Yao's three-way decision system; 3WD survey under incomplete information 2025. [arXiv](https://arxiv.org/abs/2512.21421) · [TAO model](https://journals.sagepub.com/doi/10.3233/JIFS-202207)
- **Belnap–Dunn four values and inconsistent database queries**: BD⊥ extension for inconsistent databases with NULL. [SACS](https://publications.info.uaic.ro/scientific-annals-of-computer-science/sacs-volumes/xxxiii-2/belnap-dunn-logic-and-query-answering-in-inconsistent-databases-with-null-values/)
- **Paraconsistent Logic** (SEP entry) — logical background for tolerating contradiction. [SEP](https://plato.stanford.edu/archives/fall2006/entries/logic-paraconsistent/)

## 6. Risks and boundaries

- **Scale**: exact counting is exponential in the worst case; must use component decomposition + limits + sampling fallback, and "cannot compute" must fail explicitly (repo convention: not found ≠ no problem).
- **Semantics**: three-valued semantics cross-checked against the SQL standard first, then talk about cleaning effect; otherwise it is just "another kind of dirty".
- **Data**: cleaning corpus uses generators + public small samples; real personal data does not enter the repo (consistent with SCOPE.md).
- **Positioning**: `defer` (to human) is part of the design; do not pursue "fully automatic washing".
