//! gauge 规则深度守卫与解析错误辅助（拆自 `gauge.rs`，控制单文件行数）。

use crate::error::{Error, Result};

use super::GaugeRule;

pub(super) const MAX_RULE_DEPTH: usize = 128;

pub(super) fn parse_err(msg: impl Into<String>) -> Error {
    Error::Parse {
        line: 1,
        msg: msg.into(),
    }
}

/// 规则嵌套是否超过解析器同一上限（迭代检查，避免深树本身吃栈）。
pub(super) fn check_depth(rule: &GaugeRule) -> Result<()> {
    let mut stack = vec![(rule, 0usize)];
    while let Some((node, depth)) = stack.pop() {
        if depth > MAX_RULE_DEPTH {
            return Err(parse_err(format!("规则嵌套超过上限 {MAX_RULE_DEPTH}")));
        }
        if let GaugeRule::Seq { first, second } = node {
            stack.push((second, depth + 1));
            stack.push((first, depth + 1));
        }
    }
    Ok(())
}
