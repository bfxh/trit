//! 产物编排：决定哪些产物生成、按什么方式写，并返回 manifest 元数据。

use super::backend::{Backend, DirectSource};
use super::tables::{write_lookup_c, write_truth_csv};
use super::write::{output_json_len, write_artifact, write_stream_artifact};
use crate::direct;
use crate::store::ArtifactStore;
use anyhow::{Context, Result};
use serde_json::{Map, Value};
use std::path::Path;
use trit_core::Algebra;
use trit_core::value::Ternary;

/// `TRB2`：基 3 打包（5 trit/字节）+ GF(3) CRC-3 + 变量名表，见 `trb`。
fn tritbin(values: &[Ternary], alg: Algebra, names: &[String]) -> Result<Vec<u8>> {
    crate::trb::encode_named(values, alg, names)
}

/// 写产物（两条链路共用）。
///
/// `direct_source` 二者之一：`.tri` 给表达式（重写后的形态），
/// Verilog 给网表 + 选中输出；`direct` 后端需要它。
pub(crate) struct EmitRequest<'a> {
    pub out_dir: &'a Path,
    pub(crate) store: &'a ArtifactStore,
    pub header: &'a str,
    pub vars: &'a [String],
    pub values: &'a [Ternary],
    pub algebra: Algebra,
    pub rail: Option<&'a str>,
    pub direct_source: Option<DirectSource<'a>>,
    pub backend: Backend,
    pub(crate) compact: bool,
}

/// 产物生成方式：小产物整块写，大表文本走流式闭包。
enum Artifact {
    Bytes(Vec<u8>),
    Csv,
    Lookup,
}

pub(crate) fn emit_artifacts(request: EmitRequest<'_>, csv: bool) -> Result<Map<String, Value>> {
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
    let mut artifacts = vec![
        ("expr.txt", Artifact::Bytes(header.as_bytes().to_vec())),
        (
            "truth.tritbin",
            Artifact::Bytes(tritbin(values, algebra, vars)?),
        ),
    ];
    if csv && !compact {
        artifacts.push(("truth.csv", Artifact::Csv));
    }
    if !compact && backend.emits_table() {
        artifacts.push(("lookup.c", Artifact::Lookup));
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
        artifacts.push(("direct.c", Artifact::Bytes(text.into_bytes())));
    }
    if !compact && let Some(module) = rail {
        artifacts.push(("design.v", Artifact::Bytes(module.as_bytes().to_vec())));
    }
    let mut outputs = Map::new();
    for (name, artifact) in artifacts {
        let path = out_dir.join(name);
        let (hash, bytes) = match artifact {
            Artifact::Bytes(bytes) => {
                let hash = write_artifact(store, &path, &bytes)?;
                (hash, bytes.len() as u64)
            }
            Artifact::Csv => {
                write_stream_artifact(store, &path, |writer| write_truth_csv(writer, vars, values))?
            }
            Artifact::Lookup => write_stream_artifact(store, &path, |writer| {
                write_lookup_c(writer, vars, values, algebra)
            })?,
        };
        outputs.insert(name.to_string(), output_json_len(store, bytes, &hash));
    }
    Ok(outputs)
}
