# Ternary Bias Audit: Do Not Rely on Models "Imagining Ternary", Rely on Gates That Can Turn Red

Model training corpora are mostly binary; the most common mistake when writing ternary code is not a syntax error, but the third state being quietly pressed into `bool` / error codes / `else` / defaults. This does not rely on anyone "understanding ternary"; it relies on `scripts/ternary_bias_audit.py` and `scripts/mutation_check.py` turning red.

## Where the Gates Are

`python scripts/ternary_bias_audit.py` checks four hard accounts:

1. **Public surface registration**: public ternary declarations in `crates/*/src` (`pub fn/struct/enum/type/const/trait/use` and public fields, including markers `Ternary*`, `Tri*`, `Trit*`, `B4`, `Belnap*`, etc.) are registered in `scripts/ternary_bias_ledger.json`. A new crate or public ternary surface not registered turns red directly. `pub(crate)` and `tests/` do not count as public surface.
2. **API baseline + evidence**: normalized signatures of all public ternary declarations are recorded in `scripts/ternary_api_baseline.json` (key like `crates/trit-core/src/pack.rs::fn:pack_into`). When adding, deleting, or changing signatures, first add a `witness` / `truth_table` / `oracle` / `spec` evidence entry (`file` + `symbol` pointing to a real test or theorem) to ledger `api_evidence`, then run `--update-api-baseline`; without evidence the update command refuses. Currently 35 entries are proven, covering `trit-core` ternary algebra, pack and TriState three-state bus, `trit-belnap`, `trit-eval` scalar/bit-parallel evaluation and simplify, `trit-ir` evaluation and enumeration, `trit-immune` K3/Ł3 connectives, and `trit-net::forward`.
3. **Boolean leak allowlist**: public functions taking ternary inputs and returning `bool` / `Option` / `Result` (including array wrappers) are registered one by one in ledger `leak_allowlist` with category (`predicate` / `fallible` / `optional` / `reviewed`) and reason. Currently all 38 are predicates, fallible errors, or explicit optional values where "unknown is outside this domain"; new unregistered hits turn red, and entries left after deletion/change also turn red.
4. **Third-state collapse mutants**: ledger `collapse_mutants` fixes 32 entries covering 8 classes (X→False, X→True, X→bool, ¬X, ignore unknowns plane, B4 N→F, undecided→pass, F3 digit 2), across 21 crates: all 19 `logic`-domain crates (`trit-core`, `trit-belnap`, `trit-eval`, `trit-ir`, `trit-immune`, `trit-graph`, `trit-orch`, `trit-re`, `trit-bdd`, `trit-mdd`, `trit-clean`, `trit-circuit`, `trit-machines`, `trit-count`, `trit-doctor`, `trit-evidence`, `trit-gamescan`, `trit-schedule`, `trit-unsafe`), plus `trit-codec`, `trit-net`. Each entry finds a unique item by name in `scripts/mutants/*.json`, anchor (`file` + `old`) exists and appears exactly once, test `filter` non-empty; missing class, missing entry, anchor drift, or any `logic` domain crate without its own collapse mutant turns red directly.

Commands:

- Audit: `python scripts/ternary_bias_audit.py`
- Self-test: `python scripts/ternary_bias_audit.py --self-test`
- Inventory: `python scripts/ternary_bias_audit.py --inventory`
- Update API baseline (add evidence first): `python scripts/ternary_bias_audit.py --update-api-baseline`
- Run collapse mutants themselves (example): `python scripts/mutation_check.py --pkg trit-core --only "压成"`; CI runs the full set per package, not relying on `--only`.

Note: the audit script only checks "registration, evidence file/symbol existence, classification, anchor". Whether a mutant is killed by tests is evidenced by `scripts/mutation_check.py`; if tests do not turn red, it does not pass.

## One-Page Review Card

Before merge only five things count; missing one blocks merge:

1. **Domain / algebra**: state clearly which of K3, Ł3, B3, Belnap B4, F3, balanced ternary, or ternary weights. Writing "ternary" alone is not enough; if a function spans two algebras, list tests separately. See [TERNARY-BOUNDARIES.md](../positioning/TERNARY-BOUNDARIES.md) and [TERMINOLOGY.md](../specs/TERMINOLOGY.md).
2. **Truth table or oracle**: pure ternary operations with arity ≤ 3 get a complete 3^n table or exhaustive tests; larger ones get an independent oracle, algebraic laws, and counterexamples. Testing only 0/1 does not count as coverage. Counterexamples pin these equalities: `True & Unknown = Unknown`、`False | Unknown = Unknown`、`!Unknown = Unknown`、`Unknown ^ True = Unknown`、B4's N is not F, F3 digit 2 participates mod 3.
3. **Third-state witness**: every ternary state must be distinguishable; `Unknown` cannot fall into `false` / `None` / `Err` / default branches; if a public API returns `bool` or an error code, the function name and docs state "X rejected/unknown", and a ternary entry point also exists.
4. **Public API evidence**: new or changed public ternary APIs have locatable evidence in `api_evidence`; when a new ternary input returns `bool` / `Option` / `Result`, either change it to a ternary return or state category and reason in `leak_allowlist`.
5. **Collapse mutant**: a PR changing ternary semantics turns the corresponding collapse mutant from green to red (`scripts/mutation_check.py`); when adding semantic entry points, add names to `collapse_mutants` instead of only adding prose.

Two boundaries, do not confuse:

- Using 2 bit/trit and dual rails `(ones, unknowns)` on binary hardware is host cost, not a wrapper.
- A wrapper is: `X` does not participate in computation and only serves as error/default/missing value; or calling weights `-1/0/+1` ternary logic. The former turns the third-state witness red, the latter is registered by `domain` (`weights` is not `logic`).

## Current Inventory

`2026-12-26` baseline: 34 crates, 525 public ternary declarations; API baseline 525 items, evidence 35 entries; boolean/option leak allowlist 38 entries; fixed collapse mutants 32 entries covering 8 classes and 21 crates (including all 19 `logic` domain crates). When adding public surface, signatures, leak hits, or baseline changes, update ledger and evidence, then run the audit commands above; documentation-only changes do not count.