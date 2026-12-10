//! 复核结论的强度后缀：界小于多模乘积才是整数恒等，否则只能算模下相等。复核器自己重算界，不读证书里的 `integer_bound`。
use anyhow::Result;

use super::super::super::report;
use super::super::multi::width::{bound, product};
use crate::output::Format;

pub(super) fn report_proven(
    left: &str,
    right: &str,
    moduli: &[u64],
    form: &str,
    format: Format,
) -> Result<()> {
    let parts: Vec<String> = moduli.iter().map(|m| format!("Z/{m}Z")).collect();
    let ring = parts.join("×");
    let tail = match bound(left, right)? {
        Some(total) if product(moduli).is_some_and(|space| total < space) => {
            format!("，系数界 {total} < 多模乘积 → 整数恒等")
        }
        _ => "（不是整数恒等）".to_string(),
    };
    let note = format!("{ring} 模展开（{} 个模数，{form}）{tail}", moduli.len());
    report(Ok("proven"), &note, format)
}
