# trit-evidence: search-evidence aggregation foundation (M0)

A **pure evidence algebra** for search/research agents: no network, no crawling, no storing body text; only turns "who, in which independent group, what provenance, supports or opposes" into a recomputable `T/F/B/N` verdict, and judges whether a retrieval's coverage ledger is qualified to say "not found".

Product integration (query planning, federated retrieval, crawling, answer assembly, evaluation) lives in `bfxh/trit-search`, not in the main repo. Design and acceptance in `docs/specs/SEARCH-EVIDENCE-TASK.md`.

## Why not majority vote

When the same wire story is republished by 20 outlets, majority vote treats it as 20 votes. `trit-evidence` first deduplicates by **independent group**: within a group, use Belnap credulous merge (two-rail OR, preserving conflict), group weight takes the group's maximum; only between groups does quality count. So republishing can only contribute one group, cannot stuff the ballot.

## Data structures

```text
Provenance { source, group, tier, reliability }
Assertion  { claim, source, stance: B4 }
```

- `B4` directly uses `trit-belnap`'s `T / F / B / N`: `B` means the source gives both supporting and opposing evidence.
- `Tier` prior: primary 1000 / peer-reviewed 900 / preprint 600 / media 400 / blog 300 / content farm 100 / anonymous 50 (permille).
- `reliability` can override the prior with measured value; capped at 1000.
- Unregistered sources are treated as anonymous, each in its own group (group id = `u32::MAX - source`), never pooled with explicit groups.

## PIC verdict

```text
T  ⇔ S ≥ θ  ∧  G_s ≥ k  ∧  S ≥ λ·R
F  ⇔ R ≥ θ  ∧  G_a ≥ k  ∧  R ≥ λ·S
B  ⇔ S,R ≥ θ/2  ∧  S < λ·R  ∧  R < λ·S
N  其余
```

Defaults `θ=1500` (1.5 full-weight sources), `k=2` (two independent groups), `λ=3000` (3× dominance). `k≥2` is a hard gate: one authoritative source can only contribute quality, not decide truth alone.

A `B` group's quality counts into both `S` and `R`, so "conflict within one source" is not treated as one-sided support.

## Coverage ledger

`judge_coverage(&[AdapterReport])` records per adapter reachable / blind spot / failure / hits:

| Case | Verdict |
|---|---|
| No adapters | `N` |
| All empty and has blind spot/failure | `N` |
| All empty and all reachable | `F` |
| Has hits but also blind spot/failure | `B` |
| Has hits, no blind spot, ≥2 adapters hit | `T` |
| Has hits, no blind spot, single adapter hit | `B` |

Failure is treated as blind spot. `N` is not `F`: `F` is "looked, not there", `N` is "didn't look everywhere, don't know".

## Junk-source scorecard

`QualityCard` folds source signals into an integer score and three dispositions:

- **Hard veto**: retraction / paper mill / predatory journal → `Drop`;
- `< 200` → `Drop`; `< 450` → `Downrank` (weight ×0.5); rest → `Keep`.

It only judges source-level signals, cannot judge "the paper's conclusion itself is wrong". `Keep` only means allowed into the evidence pool, not true.

## API

| API | Purpose |
|---|---|
| `Assertion::new(claim, source, stance)` | Construct a source stance |
| `Provenance::new(source, group, tier)` | Construct provenance by tier prior |
| `Provenance::with_reliability(w)` | Override measured reliability (capped at 1000) |
| `aggregate(claim, assertions, sources, config)` | Aggregate one assertion, returns `Consensus` |
| `judge_coverage(&reports)` | Coverage ledger verdict |
| `QualityCard::verdict()` | Junk-source three-tier disposition |
| `QualityCard::weight_permille()` | Weight multiplier for the disposition |

`Consensus` also gives `verdict`, `support`, `refute`, `groups_for`, `groups_against`, `groups_total`, convenient for ledger disk output and cross-checking.

## Example

```rust
use trit_belnap::B4;
use trit_evidence::{
    aggregate, Assertion, ClaimId, ConsensusConfig, GroupId, Provenance, SourceId, Tier,
};

fn main() {
    let sources = [
        Provenance::new(SourceId::new(1), GroupId::new(1), Tier::PeerReviewed),
        Provenance::new(SourceId::new(2), GroupId::new(2), Tier::Preprint)
            .with_reliability(700),
    ];
    let assertions = [
        Assertion::new(ClaimId::new(7), SourceId::new(1), B4::T),
        Assertion::new(ClaimId::new(7), SourceId::new(2), B4::T),
    ];
    let consensus = aggregate(
        ClaimId::new(7),
        &assertions,
        &sources,
        ConsensusConfig::default(),
    );
    assert_eq!(consensus.verdict, B4::T);
    assert_eq!(consensus.support, 1_600);
}
```

## Readings (local M0)

- `cargo test -p trit-evidence`: **36 tests**, all green;
- Performance budget: 10,000 assertions × 20 rounds aggregation, debug test binary **about 0.10s** (including constructing 10k sources/assertions), budget 2s;
- `cargo clippy -p trit-evidence --all-targets -- -D warnings`: clean.

## Negative results (summary)

E1 synthetic evidence field (test 12 seeds ×1500): simple majority hallucination **11.36%**, trust-most-authoritative-only **7.86%**, per-source B4 consensus **2.02% but 80.96% abstention**, PIC **0.23% hallucination / 34.38% expressible / 52.40% abstention**. PIC's conservatism is deliberate: rather abstain than write single-source republishing as true.

E2: junk drop recall **96.19%**, leak into body **0.88%**, normal source retention **95.00%**, false drop **3.25%**.

E3: same query on arXiv = **0**, OpenAlex = **211,232**; Crossref's self-reported 15 million is broad matching, not coverage. A single source would give opposite conclusions, so coverage must be accounted per adapter.

Full readings and reproduction notes in `docs/specs/SEARCH-EVIDENCE-TASK.md`.

## What it does not do

- No query planning, federated retrieval, crawling, caching, answer generation, UI;
- No training / embeddings / reranker;
- No body text stored; only opaque `ClaimId` and source/group/stance;
- Does not stuff a full search engine into the main repo.