# Local codebase full-scan readings (2026-11-23)

> First full readings of `trit-data repo` + R1 dependency graph on real repos.
> The purpose is not to grade "data quality", but to confirm scanning/parsing doesn't crash on real trees, metrics are reproducible,
> and to measure what makes up the parse rate.

## Command

```bash
cargo run -q -p trit-data --bin trit-data -- repo --repo <目录> --out <输出目录>
```

Outputs: `repo.units.jsonl` (one RepoUnit per file), `repo.deps.json`
(nodes + edges + stats), `repo.report.json` (language/license/coverage/dependency stats).

## Readings

| Repo | Files | Main languages | Generated | Test files | Dependency edges | In-repo / unresolved | Parse rate | Source files with tests | Test associations | On cycles |
|---|---|---|---|---|---|---|---|---|---|---|
| trit-sec-halluc | 1808 | rust 1341 / md 169 / py 124 / toml 65 | 13 | 273 | 1529 | 1529 / 7608 | 16.7% | 107 | 433 | 101 |
| trit-kernel | 175 | rust 148 / md 20 / toml 6 | 0 | 58 | 116 | 116 / 927 | 11.1% | 34 | 86 | 4 |
| trit-fabric | 37 | java 28 / md 5 / py 3 | 0 | 3 | 60 | 60 / 121 | 33.1% | 0 | 0 | 0 |
| trit-mc | 32 | rust 20 / md 6 / toml 3 | 0 | 1 | 44 | 44 / 84 | 34.4% | 2 | 2 | 0 |

Licenses: trit-sec-halluc MIT 1808, trit-kernel MIT 175, trit-mc MIT 32,
trit-fabric `missing` 37 (no LICENSE/COPYING/NOTICE at repo root; scanning doesn't guess by walking up directories).

## Interpretation

- **Parse rate is not a quality score**: most of `unresolved` are external dependencies (`std::*`, `serde`,
  `tokio` etc.) and third-party package names, which naturally don't map to in-repo files. To evaluate "dependency closure",
  look at in-repo edges / in-repo resolvable imports, not this page's 16.7%.
- **`imports_unknown` is a language coverage gap**: trit-sec-halluc's 331 files are
  markdown / toml / yaml / protobuf and other files with no import syntax, not parse failures.
- **101 on cycles is file-level cycles**: Rust `mod` declarations and `use` referencing each other (`lib.rs` ↔ submodules)
  naturally form cycles; Kahn counting is for finding "duplicate-reference cycles", not an error signal.
- **Test associations are usable**: trit-sec-halluc has 107 source files with corresponding tests, 433 association edges;
  trit-kernel 86 edges; `trit-fabric`'s Java tests are named `*Test.java`,
  not covered by the current convention (R2 adds the JUnit convention).
- **Generated files and licenses**: all 13 generated files are marked outside `target/`;
  `trit-fabric` missing a license is a repo fact; the data card records `license_missing` honestly.

## Known gaps (R2)

1. Break down `unresolved`: external dependencies / parse failures / dynamic imports (`importlib`, `require` variables).
2. Complete test conventions: `*Test.java` / `*IT.java`, `pytest`'s `conftest.py`, Rust `#[cfg(test)]` inline.
3. Retrieval context: BM25 + dependency closure, recording the hash of the context actually fed in.
4. Dedup: file-level MinHash, keep only one copy across fork duplicates.

## R2 measurements (2026-11-23)

**Dedup** (`repo --repo .`, 1827 files, release binary 1.2s)

| Kind | Groups | Details |
|---|---|---|
| Exact (SHA-256) | 2 | `benchmarks/dot_variants/main.rs` = `.../src/main.rs`; `trit-wspace/examples/adaptive_defense/metrics.rs` = `creative_priming/metrics.rs` |
| Near (MinHash) | 2 | Three trit-wspace `metrics.rs` files similar at 0.936; `evolution/metrics.rs` and `spam_redteam/metrics.rs` similar at 0.801 |

Skipped 304 files (test files / <200B / >1MB / non-UTF-8); the skipped count is recorded, not silently dropped.

**Retrieval context** (`repo --context "bm25 context bundle"`, 5.7s including scan)

```json
{"kind": "trit-data-context", "budget_tokens": 8000, "total_tokens": 3732,
 "bundle_sha256": "ff3387f2…", "files": 10}
```

- 8 BM25 hits (`context.rs` / `context_tests.rs` / `repo_context.rs` top three,
  plus the docs plan and repo_opts.rs), 2 added by dependency closure (`repo.rs`, `code_quality.rs`).
- `bundle_sha256` is a content-level fingerprint over the selected files' "path + content"; the same query can be recomputed and compared.
- Budget is counted in word-level tokens; hits/dependencies over budget are skipped, file contents are not truncated.

## Data pipeline (2026-11-23)

```bash
cargo run -q --release -p trit-data --bin trit-data -- pipeline --repo <目录> --out <目录>
```

Flow: `repo` scan → repo-level quality gates (`repo_gate`) → `accepted/deferred/rejected.jsonl`
+ `pipeline.report.json` + `dataset_card.json` + `manifest.json` (content-level manifest).

Same entry point for trajectories (2026-11-23):

```bash
cargo run -q --release -p trit-data --bin trit-data -- pipeline \
  --trajectories crates/trit-data/testdata/trajectories.jsonl \
  --out pipelines-out/trajectories --no-lang-quality \
  --cmd "sed s/^/first/" --mix-total 2
```

`--trajectories` recursively collects `*.jsonl`, chains the three gate branches → optional rewrite (only deferred) →
mixes by label quota; outputs include `trajectory.pipeline.report.json` and `mixed.jsonl`;
`.github/workflows/data-pipeline.yml` runs this command every round and posts the report into the summary.

Repo-level gates:

| Gate | Type | Criterion |
|---|---|---|
| `schema` | reject | path/lang empty or bytes=0 |
| `unknown_lang` | reject | Language not recognized |
| `generated` | reject | Auto-generated marker (can turn off with `--allow-generated`) |
| `duplicate` | reject | Non-first copy in an exact/near duplicate group (can turn off with `--allow-duplicates`) |
| `license` | reject/defer | `--strict-license` rejects; `--require-license` downgrades to defer |
| `imports_unknown` | defer | Language has no import syntax (markdown/toml etc.) |
| `no_test` | defer | `--require-tests` and no test association |
| `too_large` | defer | >1MB |

Measured (this repo, 1831 files, 1.1s):

```json
{"files": 1836, "decisions": {"accept": 1444, "defer": 374, "reject": 18},
 "reasons": {"duplicate": 5, "generated": 13, "imports_unknown": 331, "no_test": 67}}
```

Test coverage has two levels; the `no_test` soft gate accepts level two:

| Level | Criterion | Use |
|---|---|---|
| File level | `inline_tests` (Rust `#[cfg(test)]`) or `tests` nonempty (same-name/convention match, incl. JUnit) | Data card `coverage.tests` |
| Crate level | Any file in the same `Cargo.toml` crate has file-level tests | Only for the `no_test` soft gate |

Evolution: initially no_test 1435 / accept 372 → after inline-test detection 1128 / 680 →
after crate level + same-directory unique candidate **67 / 1444**. The remaining 67 are files without a test crate or without a matchable
test; `coverage.tests` is still **file-level** (0.228), crate-level coverage isn't counted into the data card.

- `no_test` is the majority: many files in this repo have no same-name/same-crate test association (R2's test matching only follows conventions).
- `duplicate` 5 is consistent with `repo.dup.json`'s 2 exact + 2 near groups (everything in a group except the first is rejected).
- The data card records `sources / licenses / languages / coverage / deps / duplicates`;
  `manifest.hash` is a content-level fingerprint over the output file set; re-runs are reproducible.
- With `--repo .` the data card's source name is `.` (empty basename); use the directory name or an absolute path to get a readable name.