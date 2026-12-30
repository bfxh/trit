//! gauge 规则构造上限与平衡折叠：避免深 `Seq` 递归栈溢出和规则表放大。

use crate::error::{Error, Result};

use super::GaugeRule;

pub(super) const MAX_NORMALIZE_RULES: usize = 65_536;

pub(super) fn push(rules: &mut Vec<GaugeRule>, rule: GaugeRule) -> Result<()> {
    if rules.len() >= MAX_NORMALIZE_RULES {
        return Err(Error::Wire(format!(
            "gauge normalize 规则数超过上限 {MAX_NORMALIZE_RULES}"
        )));
    }
    rules.push(rule);
    Ok(())
}

pub(super) fn fold_balanced(mut rules: Vec<GaugeRule>) -> GaugeRule {
    while rules.len() > 1 {
        let mut next = Vec::with_capacity(rules.len().div_ceil(2));
        let mut iter = rules.into_iter();
        while let Some(first) = iter.next() {
            match iter.next() {
                Some(second) => next.push(GaugeRule::Seq {
                    first: Box::new(first),
                    second: Box::new(second),
                }),
                None => next.push(first),
            }
        }
        rules = next;
    }
    rules.pop().unwrap_or(GaugeRule::Nop)
}
