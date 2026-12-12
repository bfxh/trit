use trit_wspace::Trit;

/// 一条 WSP 编辑；`scale` 用 f32 位模式，Lean 侧按 `UInt32` 逐位比较。
pub enum WEdit {
    Trit(usize, usize, Trit),
    Bias(usize, Trit),
    Scale(usize, u32),
    NegateRow(usize),
    SwapRows(usize, usize),
    SetTile(usize, usize, usize, usize, Vec<Trit>),
    FillTile(usize, usize, usize, usize, Trit),
}
pub fn t(row: usize, col: usize, to: Trit) -> WEdit {
    WEdit::Trit(row, col, to)
}
pub fn b(row: usize, to: Trit) -> WEdit {
    WEdit::Bias(row, to)
}
pub fn sc(row: usize, bits: u32) -> WEdit {
    WEdit::Scale(row, bits)
}
pub fn n(row: usize) -> WEdit {
    WEdit::NegateRow(row)
}
pub fn s(a: usize, b: usize) -> WEdit {
    WEdit::SwapRows(a, b)
}
pub fn st(row: usize, rows: usize, col: usize, cols: usize, values: &[Trit]) -> WEdit {
    WEdit::SetTile(row, rows, col, cols, values.to_vec())
}
pub fn ft(row: usize, rows: usize, col: usize, cols: usize, to: Trit) -> WEdit {
    WEdit::FillTile(row, rows, col, cols, to)
}
