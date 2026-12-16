//! 单个清单任务的执行：三进制轨走 `build_source`，二进制轨跑外部命令。

use std::{path::Path, time::Instant};

use anyhow::bail;
use serde_json::{Value, json};
use trit_core::Algebra;

use super::{JobSpec, Track};
use crate::{BuildOptions, build_source, egraph::RewriteOptions};

pub(crate) fn execute_job(
    job: &JobSpec,
    algebra: Algebra,
    out_root: &Path,
    csv: bool,
    compress_text: bool,
) -> Value {
    let started = Instant::now();
    let result = match job.track {
        Track::Ternary => {
            let source = job.source.as_deref().expect("ternary 任务必有 source");
            let out = job.out.clone().unwrap_or_else(|| out_root.join(&job.name));
            build_source(
                source,
                &out,
                BuildOptions {
                    algebra,
                    force: false,
                    output: job.output.as_deref(),
                    expect: job.expect.as_deref(),
                    emit_verilog: job.emit_verilog,
                    verify_hdl: false,
                    emit_gpu: false,
                    backend: crate::artifacts::Backend::Table,
                    verify_c: false,
                    compact: false,
                    no_cache: false,
                    compress_text,
                    threads: 1,
                    egraph: RewriteOptions::default(),
                },
                csv,
            )
            .map(|summary| {
                json!({
                    "cached": summary.get("cached").cloned().unwrap_or(json!(false)),
                    "out": out.display().to_string(),
                })
            })
        }
        Track::Binary => {
            let cmd = job.cmd.as_ref().expect("binary 任务必有 cmd");
            let mut command = std::process::Command::new(&cmd[0]);
            command.args(&cmd[1..]);
            if let Some(cwd) = &job.cwd {
                command.current_dir(cwd);
            }
            // 捕获子进程输出，避免污染本工具的 JSON stdout；失败时带上尾部。
            command
                .output()
                .map_err(|error| anyhow::anyhow!("启动 {} 失败：{error}", cmd[0]))
                .and_then(|output| {
                    let status = output.status;
                    if status.success() {
                        return Ok(json!({"exit": status.code()}));
                    }
                    let stderr = String::from_utf8_lossy(&output.stderr);
                    let tail: String = stderr.chars().rev().take(400).collect::<String>();
                    let tail: String = tail.chars().rev().collect();
                    bail!("{} 失败（exit {:?}）：{}", cmd[0], status.code(), tail)
                })
        }
    };
    let ms = started.elapsed().as_millis() as u64;
    match result {
        Ok(extra) => {
            let mut value = json!({
                "name": job.name,
                "track": match job.track { Track::Ternary => "ternary", Track::Binary => "binary" },
                "ok": true,
                "ms": ms,
            });
            if let (Some(map), Some(extra_map)) = (value.as_object_mut(), extra.as_object()) {
                for (key, v) in extra_map {
                    map.insert(key.clone(), v.clone());
                }
            }
            value
        }
        Err(error) => json!({
            "name": job.name,
            "track": match job.track { Track::Ternary => "ternary", Track::Binary => "binary" },
            "ok": false,
            "ms": ms,
            "error": format!("{error:#}"),
        }),
    }
}
