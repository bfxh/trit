//! 合并 target：精确 diff 的边界/可行性/健全性，以及分类、不变式与梯度回归。

#[path = "../classification.rs"]
mod classification;
#[path = "../diff_exact_bias_clear.rs"]
mod diff_exact_bias_clear;
#[path = "../diff_exact_feasible.rs"]
mod diff_exact_feasible;
#[path = "../diff_exact_rows_mag.rs"]
mod diff_exact_rows_mag;
#[path = "../diff_exact_soundness.rs"]
mod diff_exact_soundness;
#[path = "../gradient.rs"]
mod gradient;
#[path = "../invariants.rs"]
mod invariants;
#[path = "../lean_coverage.rs"]
mod lean_coverage;
#[path = "../resid_gauge.rs"]
mod resid_gauge;
#[path = "../ties.rs"]
mod ties;
#[path = "../transplant.rs"]
mod transplant;
#[path = "../trit_train_artifacts.rs"]
mod trit_train_artifacts;
