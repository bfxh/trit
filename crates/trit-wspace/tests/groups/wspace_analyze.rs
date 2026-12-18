//! 合并 target：analyze/audit/certify/gauge/explain/probe 与 CLI 回归。

#[path = "../analyze.rs"]
mod analyze;
#[path = "../audit.rs"]
mod audit;
#[path = "../certify.rs"]
mod certify;
#[path = "../certify_facts.rs"]
mod certify_facts;
#[path = "../certify_verdicts.rs"]
mod certify_verdicts;
#[path = "../cli.rs"]
mod cli;
#[path = "../explain.rs"]
mod explain;
#[path = "../gauge_check_bounds.rs"]
mod gauge_check_bounds;
#[path = "../gauge_check_construction.rs"]
mod gauge_check_construction;
#[path = "../gauge_rule.rs"]
mod gauge_rule;
#[path = "../gauge_scale_check.rs"]
mod gauge_scale_check;
#[path = "../probe.rs"]
mod probe;
