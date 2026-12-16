//! 网表与时序模型的读取。
//!
//! 这些函数原先堆在 `main.rs` 末尾：`main.rs` 是「CLI 定义 + 分发」，读取文件
//! 格式不是它的职责。搬出来之后 `main.rs` 才腾得出位置给新子命令，同时也让
//! `commands/*` 的 `use crate::{load_circuit, ...}` 保持原样（`main.rs` 里
//! `pub(crate) use` 转出）。

use std::path::Path;

use anyhow::{Context, Result, bail};
use trit_circuit::circuit::Circuit;
use trit_circuit::netlist::parse_netlist;

/// 按 `--library` / `--sdf` / `--delay` 组装时序模型。
///
/// 两个来源互斥：同时给会让人以为「SDF 覆盖库」，实际是两种不兼容的延迟表。
pub(crate) fn timing_model(
    library: Option<&Path>,
    sdf: Option<&Path>,
    delay: u32,
    load_delay: Option<u32>,
    circuit: &Circuit,
) -> Result<trit_circuit::timing::TimingModel> {
    let mut model = match (library, sdf) {
        (Some(_), Some(_)) => {
            anyhow::bail!("--library 与 --sdf 只能选一个");
        }
        (Some(library), None) => {
            let text = std::fs::read_to_string(library)
                .with_context(|| format!("无法读取时序库 {}", library.display()))?;
            trit_circuit::timing::TimingModel::from_json(&text)
                .with_context(|| format!("时序库解析失败：{}", library.display()))?
        }
        (None, Some(sdf)) => {
            let text = std::fs::read_to_string(sdf)
                .with_context(|| format!("无法读取 SDF {}", sdf.display()))?;
            let mut model = trit_circuit::sdf::timing_model_from_sdf_for(&text, circuit)
                .with_context(|| format!("SDF 解析失败：{}", sdf.display()))?;
            model.default_delay = delay;
            model
        }
        (None, None) => trit_circuit::timing::TimingModel {
            default_delay: delay,
            ..Default::default()
        },
    };
    if let Some(load) = load_delay {
        model.load_delay = load;
    }
    Ok(model)
}

/// 读取 I/O 时序约束 JSON；没给就是全默认。
pub(crate) fn load_timing_constraints(
    path: Option<&Path>,
) -> Result<trit_circuit::timing::TimingConstraints> {
    let Some(path) = path else {
        return Ok(Default::default());
    };
    let text = std::fs::read_to_string(path)
        .with_context(|| format!("无法读取时序约束 {}", path.display()))?;
    serde_json::from_str(&text).with_context(|| format!("时序约束 JSON 无效：{}", path.display()))
}

/// 按 `--from` 读一个网表。
pub(crate) fn load_circuit(path: &Path, from: &str) -> Result<Circuit> {
    let text = std::fs::read_to_string(path)
        .with_context(|| format!("无法读取网表文件 {}", path.display()))?;
    match from {
        "text" => parse_netlist(&text).with_context(|| format!("网表解析失败：{}", path.display())),
        "json" => trit_circuit::netlist::from_json(&text)
            .with_context(|| format!("JSON 解析失败：{}", path.display())),
        "verilog" => trit_circuit::verilog::parse_verilog(&text)
            .with_context(|| format!("Verilog 解析失败：{}", path.display())),
        "blif" => trit_circuit::parse_blif(&text)
            .with_context(|| format!("BLIF 解析失败：{}", path.display())),
        "aiger" => trit_circuit::parse_aiger(&text)
            .with_context(|| format!("AIGER 解析失败：{}", path.display())),
        other => bail!("未知输入格式 {other:?}，可选 text / json / verilog / blif / aiger"),
    }
}
