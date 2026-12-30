//! 多模证成的结论后缀：界先由 `cert::claim` 复核（过度声称直接拒），这里只管措辞。

use super::super::super::report;
use super::super::super::report::Note;
use super::super::cert::claim;
use super::super::cert_form::note;
use anyhow::Result;

pub(super) fn report_proven(
    left: &str,
    right: &str,
    moduli: &[u64],
    value: &serde_json::Value,
) -> Result<Note> {
    let exact = claim::multi::run(left, right, moduli, value)?;
    let parts: Vec<String> = moduli.iter().map(|m| format!("Z/{m}Z")).collect();
    let ring = parts.join("×");
    let tail = exact.map_or("（不是整数恒等）".to_string(), |total| {
        format!("，系数界 {total} < 多模乘积 → 整数恒等")
    });
    let certificate = &value["certificate"];
    let text = note(certificate);
    let label = format!("{ring} 模展开（{} 个模数，{text}）{tail}", moduli.len());
    report(Ok("proven"), &label, Some(certificate))
}
