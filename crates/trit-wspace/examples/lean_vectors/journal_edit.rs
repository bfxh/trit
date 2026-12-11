//! 逐点编辑的公共类型：层快照、`WEdit` 与 Rust/Lean 两侧的字面量转换。

use trit_wspace::{Edit, Trit};

use crate::model::lean_trit;

/// 层快照：`(权重, 偏置)`。
pub type Snap = (Vec<Trit>, Vec<Trit>);

/// 一条逐点编辑（对应 `Edit::SetTrit` / `Edit::SetBias`）。
pub enum WEdit {
    /// 写权重。
    Trit(usize, usize, Trit),
    /// 写偏置。
    Bias(usize, Trit),
}

/// 写权重的简写。
pub fn t(row: usize, col: usize, to: Trit) -> WEdit {
    WEdit::Trit(row, col, to)
}

/// 写偏置的简写。
pub fn b(row: usize, to: Trit) -> WEdit {
    WEdit::Bias(row, to)
}

/// 一条 `WEdit` → Rust 编辑（`layer` 固定 0，多层版本在 `journal_net`）。
pub fn edit(e: &WEdit) -> Edit {
    match *e {
        WEdit::Trit(row, col, to) => Edit::SetTrit {
            layer: 0,
            row,
            col,
            to,
        },
        WEdit::Bias(row, to) => Edit::SetBias { layer: 0, row, to },
    }
}

/// 一条 `WEdit` → Lean 构造子字面量。
pub fn lit(e: &WEdit) -> String {
    match *e {
        WEdit::Trit(row, col, to) => format!(".trit {row} {col} {}", lean_trit(to)),
        WEdit::Bias(row, to) => format!(".bias {row} {}", lean_trit(to)),
    }
}
