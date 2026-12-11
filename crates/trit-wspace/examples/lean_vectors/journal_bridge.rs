use trit_wspace::Trit;
/// 层快照：`(权重, 偏置, scale 位模式)`。
pub type Snap = (Vec<Trit>, Vec<Trit>, Vec<u32>);

/// 撤销段：单层用例（`JournalCase`）+ 多层用例（`NetJournalCase`）。
pub fn render(cases: &[String], net_cases: &[String]) -> String {
    let mut out = super::journal_render::render(cases);
    out.push_str(&super::journal_net::render(net_cases));
    out
}
