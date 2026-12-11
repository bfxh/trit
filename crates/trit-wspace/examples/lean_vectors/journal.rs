//! 撤销向量段：逐点编辑（写权重 / 写偏置）+ 应用、撤销的 Rust 实跑。
#[path = "journal_case.rs"]
mod journal_case;
#[path = "journal_edit.rs"]
mod journal_edit;
#[path = "journal_net.rs"]
mod journal_net;
#[path = "journal_render.rs"]
mod render;
pub use journal_case::case;
pub use journal_edit::*;
pub use journal_net::nets;
pub use render::render as basics;

/// 撤销段：单层用例（`JournalCase`）+ 多层用例（`NetJournalCase`）。
pub fn render(cases: &[String], net_cases: &[String]) -> String {
    let mut out = basics(cases);
    out.push_str(&journal_net::render(net_cases));
    out
}
