//! 补丁用例表：全在界 / 同格连写 / 越界在首/中/尾 / 空补丁 / 窄层。

use trit_wspace::Trit;

use crate::model::LayerSpec;
use crate::patch::case;

/// 补丁用例表。
pub fn cases(wide: &LayerSpec, narrow: &LayerSpec) -> Vec<String> {
    vec![
        case(
            "patch_two_hits",
            wide,
            &[(0, 0, Trit::Pos), (1, 2, Trit::Neg)],
        ),
        case(
            "patch_same_cell",
            wide,
            &[(0, 1, Trit::Pos), (0, 1, Trit::Neg)],
        ),
        case(
            "patch_oob_second",
            wide,
            &[(0, 0, Trit::Neg), (0, 3, Trit::Pos)],
        ),
        case(
            "patch_oob_first",
            wide,
            &[(5, 0, Trit::Pos), (0, 0, Trit::Neg)],
        ),
        case(
            "patch_oob_middle",
            wide,
            &[(0, 0, Trit::Pos), (3, 0, Trit::Zero), (1, 1, Trit::Neg)],
        ),
        case("patch_empty", wide, &[]),
        case(
            "patch_narrow_full",
            narrow,
            &[(0, 0, Trit::Neg), (1, 0, Trit::Zero), (2, 0, Trit::Pos)],
        ),
        case(
            "patch_narrow_oob",
            narrow,
            &[(2, 0, Trit::Pos), (2, 1, Trit::Pos)],
        ),
    ]
}
