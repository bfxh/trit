//! 逐点编辑的公共类型：层快照、`WEdit` 与 Rust/Lean 两侧的字面量转换。
use crate::model::lean_trit;
use trit_wspace::{Edit, Trit};
/// 层快照：`(权重, 偏置)`。
pub type Snap = (Vec<Trit>, Vec<Trit>);
/// 一条编辑：写权重 / 写偏置 / 整行取反 / 交换两行。
pub enum WEdit {
    Trit(usize, usize, Trit),
    Bias(usize, Trit),
    NegateRow(usize),
    SwapRows(usize, usize),
}
/// t/b/n/s：写权重 / 写偏置 / 取反 / 交换。
pub fn t(row: usize, col: usize, to: Trit) -> WEdit {
    WEdit::Trit(row, col, to)
}
pub fn b(row: usize, to: Trit) -> WEdit {
    WEdit::Bias(row, to)
}
pub fn n(row: usize) -> WEdit {
    WEdit::NegateRow(row)
}
pub fn s(a: usize, b: usize) -> WEdit {
    WEdit::SwapRows(a, b)
}
pub fn edit(e: &WEdit) -> Edit {
    match *e {
        WEdit::Trit(row, col, to) => Edit::SetTrit {
            layer: 0,
            row,
            col,
            to,
        },
        WEdit::Bias(row, to) => Edit::SetBias { layer: 0, row, to },
        WEdit::NegateRow(row) => Edit::NegateRow { layer: 0, row },
        WEdit::SwapRows(a, b) => Edit::SwapRows { layer: 0, a, b },
    }
}
/// 一条 `WEdit` → Lean 构造子字面量。
pub fn lit(e: &WEdit) -> String {
    match *e {
        WEdit::Trit(row, col, to) => format!(".trit {row} {col} {}", lean_trit(to)),
        WEdit::Bias(row, to) => format!(".bias {row} {}", lean_trit(to)),
        WEdit::NegateRow(row) => format!(".negateRow {row}"),
        WEdit::SwapRows(a, b) => format!(".swapRows {a} {b}"),
    }
}
