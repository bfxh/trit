//! `--check` 的结果输出：文本一行；JSON 带 `checked` / `backend` / `verdict`，模 `n` 另带 `tables` 与 `items`。

use anyhow::Result;
use serde_json::{Value, json};

use super::modn::cert_form;
use crate::output::Format;

pub(crate) fn report(
    checked: Result<&'static str>,
    backend: &str,
    certificate: Option<&Value>,
    format: Format,
) -> Result<()> {
    let kind = match checked {
        Ok(kind) => kind,
        Err(error) => {
            eprintln!("复核失败：{error:#}");
            std::process::exit(1)
        }
    };
    if format == Format::Json {
        let mut body = json!({"checked": true, "backend": backend, "verdict": kind});
        if let Some(certificate) = certificate {
            body["tables"] = json!(cert_form::tables(certificate));
            if let Some(items) = cert_form::items(certificate) {
                body["items"] = json!(items);
            }
        }
        println!("{}", serde_json::to_string_pretty(&body)?);
    } else {
        println!("复核通过：{backend} / {kind}");
    }
    Ok(())
}
