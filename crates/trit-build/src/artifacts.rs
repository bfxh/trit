//! 产物层：`expr.txt` / `truth.csv` / `truth.tritbin` / `lookup.c` / `direct.c` / `design.v`。
//!
//! 从 `main.rs` 拆出来：主流程只负责“算”，这里只负责“写”。拆的理由是
//! `main.rs` 已经顶到 783 行的模块预算，加一个后端就得先腾地方 —— 按仓库规矩
//! 「要腾地方就拆，别抬台账」。

use std::path::Path;

use anyhow::{Context, Result};
use serde_json::{Value, json};
use trit_core::Algebra;
use trit_core::value::Ternary;

use crate::direct;
use crate::store::ArtifactStore;

mod backend;
mod lookup;
pub(crate) use backend::{Backend, DirectSource};
pub(crate) use lookup::lookup_c;

fn trit_i8(value: Ternary) -> i8 {
    match value {
        Ternary::True => 1,
        Ternary::Unknown => 0,
        Ternary::False => -1,
    }
}

pub(crate) fn truth_csv(vars: &[String], values: &[Ternary]) -> String {
    let mut text = String::new();
    text.push_str("code,");
    for var in vars {
        text.push_str(var);
        text.push(',');
    }
    text.push_str("verdict\n");
    for (code, value) in values.iter().enumerate() {
        text.push_str(&code.to_string());
        text.push(',');
        let mut rest = code;
        for _ in vars {
            let digit = rest % 3;
            rest /= 3;
            text.push_str(match digit {
                0 => "-1",
                1 => "0",
                _ => "1",
            });
            text.push(',');
        }
        text.push_str(match value {
            Ternary::False => "-1",
            Ternary::Unknown => "0",
            _ => "1",
        });
        text.push('\n');
    }
    text
}

/// `TRB2`：基 3 打包（5 trit/字节）+ GF(3) CRC-3 + 变量名表，见 `trb`。
fn tritbin(values: &[Ternary], alg: Algebra, names: &[String]) -> Result<Vec<u8>> {
    crate::trb::encode_named(values, alg, names)
}

pub(crate) fn write_artifact(store: &ArtifactStore, path: &Path, bytes: &[u8]) -> Result<String> {
    store.put_and_write(bytes, path)
}

/// manifest 里的单个产物元数据；`stored` 是 blob 实际占用（压缩后）字节。
pub(crate) fn output_json(store: &ArtifactStore, bytes: &[u8], hash: &str) -> Value {
    let stored = store.stored_len(hash).unwrap_or(bytes.len() as u64);
    json!({"bytes": bytes.len(), "hash": hash, "stored": stored})
}

/// 写产物（两条链路共用）。
///
/// `direct_source` 二者之一：`.tri` 给表达式（重写后的形态），
/// Verilog 给网表 + 选中输出；`direct` 后端需要它。
pub(crate) struct EmitRequest<'a> {
    pub out_dir: &'a Path,
    pub store: &'a ArtifactStore,
    pub header: &'a str,
    pub vars: &'a [String],
    pub values: &'a [Ternary],
    pub algebra: Algebra,
    pub rail: Option<&'a str>,
    pub direct_source: Option<DirectSource<'a>>,
    pub backend: Backend,
    pub compact: bool,
}

pub(crate) fn emit_artifacts(request: EmitRequest<'_>) -> Result<serde_json::Map<String, Value>> {
    let EmitRequest {
        out_dir,
        store,
        header,
        vars,
        values,
        algebra,
        rail,
        direct_source,
        backend,
        compact,
    } = request;
    let csv = if compact {
        None
    } else {
        Some(truth_csv(vars, values))
    };
    let blob = tritbin(values, algebra, vars)?;
    let mut artifacts = vec![
        ("expr.txt", header.as_bytes().to_vec()),
        ("truth.tritbin", blob),
    ];
    if let Some(csv) = &csv {
        artifacts.push(("truth.csv", csv.as_bytes().to_vec()));
    }
    if !compact && backend.emits_table() {
        artifacts.push(("lookup.c", lookup_c(vars, values, algebra).into_bytes()));
    }
    if !compact && backend.emits_direct() {
        let source = direct_source
            .context("--backend direct/both 需要可降级的表达式或网表（当前构建没有）")?;
        let text = match source {
            DirectSource::Expr(expr) => direct::emit(expr, vars, algebra)?,
            DirectSource::Netlist { circuit, output } => {
                direct::emit_netlist(circuit, output, vars, algebra)?
            }
        };
        artifacts.push(("direct.c", text.into_bytes()));
    }
    if !compact && let Some(module) = rail {
        artifacts.push(("design.v", module.as_bytes().to_vec()));
    }
    let mut outputs = serde_json::Map::new();
    for (name, bytes) in artifacts {
        let hash = write_artifact(store, &out_dir.join(name), &bytes)?;
        outputs.insert(name.to_string(), output_json(store, &bytes, &hash));
    }
    Ok(outputs)
}
