use crate::model::{lean_trit, lean_trits};
use trit_wspace::{Edit, Trit};
pub enum WEdit {
    Trit(usize, usize, Trit),
    Bias(usize, Trit),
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
/// `(layer, WEdit)` → Rust 编辑。
pub fn edit_at(layer: usize, e: &WEdit) -> Edit {
    match *e {
        WEdit::Trit(row, col, to) => Edit::SetTrit {
            layer,
            row,
            col,
            to,
        },
        WEdit::Bias(row, to) => Edit::SetBias { layer, row, to },
        WEdit::NegateRow(row) => Edit::NegateRow { layer, row },
        WEdit::SwapRows(a, b) => Edit::SwapRows { layer, a, b },
        WEdit::SetTile(row, rows, col, cols, ref values) => Edit::SetTile {
            layer,
            row_start: row,
            rows,
            col_start: col,
            cols,
            values: values.clone(),
        },
        WEdit::FillTile(row, rows, col, cols, to) => Edit::FillTile {
            layer,
            row_start: row,
            rows,
            col_start: col,
            cols,
            to,
        },
    }
}
/// 单层编辑（`layer = 0`）。
pub fn edit(e: &WEdit) -> Edit {
    edit_at(0, e)
}
/// 一条 `WEdit` → Lean 构造子字面量。
pub fn lit(e: &WEdit) -> String {
    match *e {
        WEdit::Trit(row, col, to) => format!(".trit {row} {col} {}", lean_trit(to)),
        WEdit::Bias(row, to) => format!(".bias {row} {}", lean_trit(to)),
        WEdit::NegateRow(row) => format!(".negateRow {row}"),
        WEdit::SwapRows(a, b) => format!(".swapRows {a} {b}"),
        WEdit::SetTile(row, rows, col, cols, ref values) => {
            format!(".setTile {row} {rows} {col} {cols} {}", lean_trits(values))
        }
        WEdit::FillTile(row, rows, col, cols, to) => {
            format!(".fillTile {row} {rows} {col} {cols} {}", lean_trit(to))
        }
    }
}
