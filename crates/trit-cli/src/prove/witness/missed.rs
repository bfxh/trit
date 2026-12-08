//! 判不了时的输出：结论种类、试了多少点、后端、原因，以及该往哪走。

use std::fmt::Write as _;

use anyhow::Result;
use serde_json::json;

use super::super::{ProveArgs, base_json, emit};
use super::POINTS;

/// 判不了时要说清的四件事：哪一种判不了、试了多少点、哪一段网格、为什么。
pub(super) struct Missed {
    kind: &'static str,
    points: usize,
    backend: String,
    cause: String,
    hint: &'static str,
}

impl Missed {
    /// 抽样网格跑完也没分开：这些点相等推不出恒等。
    pub(super) fn sampled(deep: &str) -> Self {
        Self {
            kind: "no-witness",
            points: POINTS.len(),
            backend: deep.to_string(),
            cause: "这些赋值点上两侧都相等".to_string(),
            hint: "抽样不等于证明；换 --int 或默认流水线继续",
        }
    }

    /// 网格点数够，但有 `failed` 点算不出来——那些点上的相等不能采信。
    pub(super) fn overflow(points: usize, failed: usize) -> Self {
        Self {
            kind: "overflow",
            points,
            backend: format!("完备网格 {points} 点"),
            cause: format!("其中 {failed} 点算不出可信数值（溢出或分母为零），不能采信"),
            hint: "换 --mod-n 或 --int 继续",
        }
    }
}

pub(super) fn emit_missed(
    missed: &Missed,
    left: &str,
    right: &str,
    opts: &ProveArgs,
) -> Result<()> {
    let mut json = base_json("witness", left, right, None);
    json["verdict"] = json!("unknown");
    json["strength"] = json!("none");
    json["route"] = json!("witness");
    json["reason"] = json!({"kind": missed.kind, "points": missed.points});
    let mut text = String::new();
    let _ = writeln!(text, "判不了：{left} ≢ {right}");
    let _ = writeln!(text, "  后端：整数赋值（{}）", missed.backend);
    let _ = writeln!(text, "  原因：{}", missed.cause);
    let _ = writeln!(text, "  提示：{}", missed.hint);
    emit(&json, &text, opts)?;
    std::process::exit(1)
}
