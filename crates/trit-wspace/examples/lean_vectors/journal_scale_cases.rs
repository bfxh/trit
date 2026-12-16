//! scale 编辑的撤销用例（与基础逐点用例分开，压住单文件行数）。

use crate::journal::{case, sc};
use crate::model::LayerSpec;

/// `SetScale` 正常写回与非法位模式两条用例。
pub fn cases(wide: &LayerSpec) -> Vec<String> {
    vec![
        case(
            "journal_scale",
            wide,
            &[sc(0, 0x40400000), sc(1, 0x3f000000)],
        ),
        case("journal_scale_bad", wide, &[sc(0, 0x7fc00000)]),
    ]
}
