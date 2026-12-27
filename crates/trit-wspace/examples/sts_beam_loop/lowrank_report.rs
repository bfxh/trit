//! 结构编辑（低秩 / 块对角低秩）的单切分报告入口。
#[path = "structural_report.rs"]
mod structural_report;
pub(crate) use structural_report::run;
