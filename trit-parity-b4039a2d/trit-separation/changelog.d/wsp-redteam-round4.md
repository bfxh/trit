### Fixed
- Hardened audit shard checkpoints in trit-wspace: verify checkpoint artifact checksum, oracle table, and replay counters against the shard prefix (`shard::verify_checkpoint`, shared by MCP `wsp_audit_shards` and CLI `audit-shards`).
- Domain oracle JSON now validates `vars` and table length/characters before allocating the expanded table (`wire::oracle_from_value`).
- `GaugeRule::parse` now has a nesting-depth limit; `normalize_rule` builds a balanced `Seq` tree and `normalize_rules` caps rule count while applying internal edits without full-net journal checksums.
- `gptq::quantize_grouped_bits` returns `Error::Wire` instead of panicking on invalid `bits`.
- CLI rejects non-UTF-8 arguments with a normal failure exit code instead of panicking.
- `Weights::to_layer_with_bias` validates non-zero dimensions, checked area, and value length before slicing.

### Tests
- Added `crates/trit-wspace/tests/redteam_round4.rs` (R19–R25; red-team total 28).
