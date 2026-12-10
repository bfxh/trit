//! `prove --check` 的入口层：读证书、单份或批量输出；批量逐份一行、末尾汇总。

use std::path::{Path, PathBuf};

use anyhow::{Result, bail};
use serde_json::Value;

use super::check_entry::evaluate;
use super::report::Note;
use crate::output::Format;

/// 一次复核失败：`reason` 给脚本，`message` 给人。
pub(crate) struct Refusal {
    pub(crate) reason: &'static str,
    pub(crate) message: String,
}

/// 读文件、解析、复核；单份与批量走同一条路。返回 `(展示名, 结论)`。
pub(crate) fn inspect(path: &Path) -> Result<(String, Note), Refusal> {
    let (name, text) = crate::stdin_io::read(path).map_err(|message| Refusal {
        reason: "io",
        message,
    })?;
    let value: Value = serde_json::from_str(&text).map_err(|error| Refusal {
        reason: "invalid-json",
        message: format!("证书 {name} 不是合法 JSON: {error}"),
    })?;
    let reason = if value["certificate"].is_null() {
        "not-a-certificate"
    } else {
        "check-failed"
    };
    evaluate(&value)
        .map(|note| (name, note))
        .map_err(|error| Refusal {
            reason,
            message: format!("{error:#}"),
        })
}

/// 单份输出：文本一行；JSON 一份对象，形状与批量之前完全一致。
pub(crate) fn print_single((line, body): &Note, format: Format) -> Result<()> {
    if format == Format::Json {
        println!("{}", serde_json::to_string_pretty(body)?);
    } else {
        println!("复核通过：{line}");
    }
    Ok(())
}

/// 失败出口：文本模式照旧只写 stderr；JSON 模式给脚本一个可解析的对象，退出码仍是 1。
pub(crate) fn refuse(format: Format, refusal: &Refusal) -> Result<()> {
    if format == Format::Json {
        let body = serde_json::json!({
            "checked": false,
            "error": refusal.message,
            "reason": refusal.reason,
        });
        println!("{}", serde_json::to_string_pretty(&body)?);
    } else {
        eprintln!("复核失败：{}", refusal.message);
    }
    std::process::exit(1)
}

/// 批量：两份以上才走这里；单份转给 `cmd_check`，输出一个字都不变。
pub(crate) fn cmd_checks(paths: &[PathBuf], format: Format) -> Result<()> {
    if let [path] = paths {
        return super::check_entry::cmd_check(path, format);
    }
    if paths.iter().any(|path| path.as_os_str() == "-") {
        bail!("标准输入只能单独复核：`--check -` 不能和其他文件并列");
    }
    let (mut passed, mut failed) = (0usize, 0usize);
    let mut items = Vec::new();
    for path in paths {
        match inspect(path) {
            Ok((name, (line, body))) => {
                passed += 1;
                if format == Format::Json {
                    let mut item = body;
                    item["path"] = serde_json::json!(name);
                    items.push(item);
                } else {
                    println!("OK   {name}：{line}");
                }
            }
            Err(refusal) => {
                failed += 1;
                if format == Format::Json {
                    items.push(serde_json::json!({
                        "path": path.display().to_string(),
                        "checked": false,
                        "reason": refusal.reason,
                        "error": refusal.message,
                    }));
                } else {
                    println!("FAIL {}：{}", path.display(), refusal.message);
                }
            }
        }
    }
    if format == Format::Json {
        let body = serde_json::json!({
            "checked": failed == 0,
            "total": paths.len(),
            "passed": passed,
            "failed": failed,
            "items": items,
        });
        println!("{}", serde_json::to_string_pretty(&body)?);
    } else {
        println!("{} 份：{passed} 通过，{failed} 失败", paths.len());
    }
    if failed > 0 {
        std::process::exit(1);
    }
    Ok(())
}
