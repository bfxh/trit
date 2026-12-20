//! WSP1 `arch` 层数与后续行数预检，避免在读取任何层之前按声明层数大块预留。

use crate::error::{Error, Result};

/// 每层至少需要 layer/scale/bias/row 四行，末尾还需要 end 与 checksum 两行。
pub(super) fn layers(declared: usize, remaining: usize, line: usize) -> Result<()> {
    let needed = declared.saturating_mul(4).saturating_add(2);
    if needed > remaining {
        return Err(Error::Parse {
            line,
            msg: format!(
                "arch 声明 {declared} 层，后续至少需要 {needed} 行，实际只有 {remaining} 行"
            ),
        });
    }
    Ok(())
}
