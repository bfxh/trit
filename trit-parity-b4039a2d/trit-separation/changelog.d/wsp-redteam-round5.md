### Fixed
- `LowRankGate` now deduplicates repeated `rows`/`cols` entries and writes gated cells directly after validation instead of building a `rows.len() * cols.len()` edit vector (duplicate indices stay idempotent).
- `Layer::with_scales` and `Layer::zeros` compute the layer area with `checked_mul` and return `Error::Wire` on overflow.
- `GaugeRule::patch` enforces the parser's `MAX_RULE_DEPTH` with an iterative depth check, and `WeightProgram::digest` hashes nested `Seq` rules iteratively.

### Tests
- Added `crates/trit-wspace/tests/redteam_round5.rs` (R26–R28; red-team total 31).
