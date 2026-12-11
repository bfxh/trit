//! 撤销用例表：两条互不相干 / 同格连写 / 整层写满 / 越界 / 空补丁。

use trit_wspace::Trit;

use crate::journal::case;
use crate::model::LayerSpec;

/// 撤销用例表。
pub fn cases(wide: &LayerSpec, narrow: &LayerSpec) -> Vec<String> {
    vec![
        case(
            "journal_two_hits",
            wide,
            &[(0, 0, Trit::Pos), (1, 2, Trit::Neg)],
        ),
        case(
            "journal_same_cell",
            wide,
            &[(0, 1, Trit::Pos), (0, 1, Trit::Neg)],
        ),
        case(
            "journal_oob_second",
            wide,
            &[(0, 0, Trit::Neg), (0, 3, Trit::Pos)],
        ),
        case("journal_empty", wide, &[]),
        case(
            "journal_narrow_full",
            narrow,
            &[(0, 0, Trit::Neg), (1, 0, Trit::Zero), (2, 0, Trit::Pos)],
        ),
    ]
}
