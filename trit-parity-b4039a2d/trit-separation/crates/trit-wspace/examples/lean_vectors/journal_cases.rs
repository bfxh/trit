//! 撤销用例表：互不相干 / 同格连写 / 写偏置 / 混合 / 越界 / 空补丁 / 窄层写满。

use trit_wspace::Trit;

use crate::journal::{b, case, t};
use crate::model::LayerSpec;
pub fn cases(wide: &LayerSpec, narrow: &LayerSpec) -> Vec<String> {
    vec![
        case(
            "journal_two",
            wide,
            &[t(0, 0, Trit::Pos), t(1, 2, Trit::Neg)],
        ),
        case(
            "journal_same",
            wide,
            &[t(0, 1, Trit::Pos), t(0, 1, Trit::Neg)],
        ),
        case("journal_bias", wide, &[b(0, Trit::Neg), b(1, Trit::Pos)]),
        case(
            "journal_mixed",
            wide,
            &[t(0, 0, Trit::Neg), b(1, Trit::Pos)],
        ),
        case("journal_oob", wide, &[t(0, 3, Trit::Pos)]),
        case("journal_empty", wide, &[]),
        case(
            "journal_narrow",
            narrow,
            &[t(0, 0, Trit::Neg), b(1, Trit::Zero), t(2, 0, Trit::Pos)],
        ),
    ]
}
