//! Fuzz target index: five parsers = the first wall against external input.
//!
//! Invariants (consistent with tests/fuzz_smoke.rs): **any input does not panic, does not hang,
//! returns only Ok or explicit Err**. The deterministic version (random byte streams, in the regular test suite) is in
//! `tests/fuzz_smoke.rs`; this directory is the libFuzzer version (coverage-guided, trigger condition:
//! nightly + cargo-fuzz).
//!
//! ```text
//! rustup install nightly && cargo install cargo-fuzz
//! cargo fuzz run json_parse -- -max_len=4096
//! ```