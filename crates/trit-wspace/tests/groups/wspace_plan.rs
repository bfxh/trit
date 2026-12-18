//! 合并 target：plan / repair / rebase / localize 与学习/程序化修复回归。

#[path = "../learned.rs"]
mod learned;
#[path = "../localize.rs"]
mod localize;
#[path = "../plan_diagnostics.rs"]
mod plan_diagnostics;
#[path = "../plan_edit.rs"]
mod plan_edit;
#[path = "../plan_lean_probe.rs"]
mod plan_lean_probe;
#[path = "../programming.rs"]
mod programming;
#[path = "../rebase.rs"]
mod rebase;
#[path = "../repair_keep.rs"]
mod repair_keep;
#[path = "../repair_row_ops.rs"]
mod repair_row_ops;
#[path = "../repair_scope.rs"]
mod repair_scope;
#[path = "../script.rs"]
mod script;
