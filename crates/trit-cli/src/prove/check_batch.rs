//! `prove --check` 的入口层：读证书、单份或批量输出；批量逐份一行、末尾汇总。

use std::path::{Path, PathBuf};

use anyhow::{Result, bail};
use serde_json::Value;

use super::check_out::{cmd, evaluate};
use super::report::Note;
use crate::output::Format;

mod manifest;

pub(crate) use manifest::{ManifestArgs, read as read_manifest};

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

/// 多份：逐份一行，末尾汇总；`manifest` 是清单来源，给了就始终按批量印。
pub(crate) fn run(paths: &[PathBuf], format: Format, manifest: Option<&Path>) -> Result<()> {
    if let (None, [path]) = (manifest, paths) {
        return cmd(path, format);
    }
    if paths.iter().any(|path| path.as_os_str() == "-") {
        bail!("标准输入只能单独复核：`--check -` 不能和其他文件并列");
    }
    if let Some(manifest) = manifest.filter(|_| format != Format::Json) {
        println!("清单 {}：{} 份", manifest.display(), paths.len());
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
        let mut body = serde_json::json!({
            "checked": failed == 0,
            "total": paths.len(),
            "passed": passed,
            "failed": failed,
            "items": items,
        });
        if let Some(manifest) = manifest {
            body["manifest"] = serde_json::json!(manifest.display().to_string());
        }
        println!("{}", serde_json::to_string_pretty(&body)?);
    } else {
        println!("{} 份：{passed} 通过，{failed} 失败", paths.len());
    }
    if failed > 0 {
        std::process::exit(1);
    }
    Ok(())
}

/// 复核入口：给了清单就按清单展开，否则按显式路径；单份仍转给 `cmd_check`。
pub(crate) fn cmd_checks(paths: &[PathBuf], manifest: Option<&Path>, format: Format) -> Result<()> {
    match manifest {
        Some(path) => run(&read_manifest(path)?, format, Some(path)),
        None => run(paths, format, None),
    }
}
