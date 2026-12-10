//! `trit ir check`：单份照旧，多份逐份一行再汇总；任一份不符整体退出 1。

use std::path::Path;

use anyhow::Result;
use serde_json::{Value, json};
use trit_ir::cert::{self, Report};

use super::CheckArgs;

pub(super) fn run(args: &CheckArgs) -> Result<()> {
    if let [path] = args.paths.as_slice() {
        return single(path, args.json);
    }
    if args.paths.iter().any(|path| path.as_os_str() == "-") {
        anyhow::bail!("标准输入只能单独复核：`ir check -` 不能和其他文件并列");
    }
    let (mut passed, mut failed) = (0usize, 0usize);
    let mut items = Vec::new();
    for path in &args.paths {
        match inspect(path) {
            Ok((name, report)) => {
                passed += 1;
                if args.json {
                    items.push(ok_body(&name, &report));
                } else {
                    println!("OK   {name}：{report}");
                }
            }
            Err((name, error)) => {
                failed += 1;
                if args.json {
                    items.push(json!({"path": name, "ok": false, "error": error}));
                } else {
                    println!("FAIL {name}：{error}");
                }
            }
        }
    }
    if args.json {
        let body = json!({
            "ok": failed == 0,
            "total": args.paths.len(),
            "passed": passed,
            "failed": failed,
            "items": items,
        });
        println!("{}", serde_json::to_string_pretty(&body)?);
    } else {
        println!("{} 份：{passed} 通过，{failed} 失败", args.paths.len());
    }
    if failed > 0 {
        std::process::exit(1);
    }
    Ok(())
}

/// 单份：输出与批量之前逐字一致（`OK`/`FAIL` 一行，失败退出 1）。
fn single(path: &Path, json_out: bool) -> Result<()> {
    match inspect(path) {
        Ok((name, report)) => {
            if json_out {
                println!("{}", report_body(&report));
            } else {
                println!("OK   {name}：{report}");
            }
            Ok(())
        }
        Err((name, error)) => {
            if json_out {
                println!("{}", json!({"ok": false, "error": error}));
            } else {
                println!("FAIL {name}：{error}");
            }
            std::process::exit(1)
        }
    }
}

/// 读一份证书并复核；失败时连展示名一起带出，批量才能逐行写清是谁。
fn inspect(path: &Path) -> std::result::Result<(String, Report), (String, String)> {
    let (name, text) =
        crate::stdin_io::read(path).map_err(|message| (path.display().to_string(), message))?;
    match cert::check(&text) {
        Ok(report) => Ok((name, report)),
        Err(error) => Err((name, error.to_string())),
    }
}

fn ok_body(name: &str, report: &Report) -> Value {
    let mut body = report_body(report);
    body["path"] = json!(name);
    body
}

fn report_body(report: &Report) -> Value {
    json!({
        "ok": true,
        "algebra": format!("{:?}", report.algebra),
        "vars": report.vars.len(),
        "nodes": report.nodes,
        "root": report.root,
        "assignments": report.assignments,
    })
}
