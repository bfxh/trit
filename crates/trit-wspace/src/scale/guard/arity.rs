//! 模式段数校验：行模式必须 2 段、块模式必须 3 段，直接构造的畸形模式不能静默失配。

use crate::error::{Error, Result};
use crate::scale::UnitPattern;

pub(super) fn check(patterns: &[UnitPattern], arity: usize) -> Result<()> {
    for pattern in patterns {
        if pattern.parts.len() != arity {
            return Err(Error::Wire(format!(
                "模式需要 {arity} 段，得到 {} 段",
                pattern.parts.len()
            )));
        }
    }
    Ok(())
}
