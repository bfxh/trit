//! `sat` feature 专属的公开 API。

pub use crate::atpg::{
    AtpgReport, CoverageStat, TestPattern, generate_tests, generate_tests_sat,
    generate_tests_sat_shared_with_jobs, generate_tests_sat_with_jobs,
};
pub use crate::bridge::{
    BridgeError, BridgeFault, BridgeMode, BridgePair, BridgeReport, generate_bridge_tests,
    generate_bridge_tests_sat, generate_bridge_tests_sat_with_jobs,
};
pub use crate::circuit::{XOutcome, XPessimismReport, analyze_x_pessimism};
