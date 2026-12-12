//! `trit ir check`：单份照旧，多份逐行再汇总；`--manifest` 从清单展开路径。

use std::path::{Path, PathBuf};

use anyhow::Result;
use serde_json::{Value, json};
use trit_ir::cert::{self, Report};

use super::CheckArgs;

mod single;

pub(super) fn run(args: &CheckArgs) -> Result<()> {
    if let Some(manifest) = &args.manifest {
        let paths = crate::prove::check_batch::read_manifest(manifest)?;
        return batch(&paths, args.json, Some(manifest));
    }
    match args.paths.as_slice() {
        [path] => single::run(path, args.json),
        paths => batch(paths, args.json, None),
    }
}

fn batch(paths: &[PathBuf], json_out: bool, manifest: Option<&Path>) -> Result<()> {
    if paths.iter().any(|path| path.as_os_str() == "-") {
        anyhow::bail!("标准输入只能单独复核：`ir check -` 不能和其他文件并列");
    }
    if let Some(manifest) = manifest.filter(|_| !json_out) {
        println!("清单 {}：{} 份", manifest.display(), paths.len());
    }
    let (mut passed, mut failed) = (0usize, 0usize);
    let mut items = Vec::new();
    for path in paths {
        match inspect(path) {
            Ok((name, report)) => {
                passed += 1;
                if json_out {
                    items.push(body(Some(&name), &report));
                } else {
                    println!("OK   {name}：{report}");
                }
            }
            Err((name, error)) => {
                failed += 1;
                if json_out {
                    items.push(json!({"path": name, "ok": false, "error": error}));
                } else {
                    println!("FAIL {name}：{error}");
                }
            }
        }
    }
    if json_out {
        let mut value = json!({
            "ok": failed == 0,
            "total": paths.len(),
            "passed": passed,
            "failed": failed,
            "items": items,
        });
        if let Some(manifest) = manifest {
            value["manifest"] = json!(manifest.display().to_string());
        }
        println!("{}", serde_json::to_string_pretty(&value)?);
    } else {
        println!("{} 份：{passed} 通过，{failed} 失败", paths.len());
    }
    if failed > 0 {
        std::process::exit(1);
    }
    Ok(())
}

/// 读一份证书并复核；失败时连展示名一起带出，批量才能逐行写清是谁。
pub(super) fn inspect(path: &Path) -> std::result::Result<(String, Report), (String, String)> {
    let (name, text) =
        crate::stdin_io::read(path).map_err(|message| (path.display().to_string(), message))?;
    match cert::check(&text) {
        Ok(report) => Ok((name, report)),
        Err(error) => Err((name, error.to_string())),
    }
}

pub(super) fn body(name: Option<&str>, report: &Report) -> Value {
    let mut value = json!({
        "ok": true,
        "algebra": format!("{:?}", report.algebra),
        "vars": report.vars.len(),
        "nodes": report.nodes,
        "root": report.root,
        "assignments": report.assignments,
    });
    if let Some(name) = name {
        value["path"] = json!(name);
    }
    value
}
