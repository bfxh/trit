//! `--check` 的结论：一行摘要与 JSON 对象，由入口决定怎么印（单份或批量）。

use anyhow::Result;
use serde_json::{Value, json};

use super::modn::cert_form;

/// 一份通过的结论：`(一行摘要, 单份模式的 JSON 对象)`。
pub(crate) type Note = (String, Value);

/// 把「重算结果」折成结论；`certificate` 只用来报表形态与项数。
pub(crate) fn report(
    checked: Result<&'static str>,
    backend: &str,
    certificate: Option<&Value>,
) -> Result<Note> {
    let kind = checked?;
    let mut body = json!({"checked": true, "backend": backend, "verdict": kind});
    if let Some(certificate) = certificate {
        body["tables"] = json!(cert_form::tables(certificate));
        if let Some(items) = cert_form::items(certificate) {
            body["items"] = json!(items);
        }
    }
    Ok((format!("{backend} / {kind}"), body))
}
