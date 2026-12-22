//! MCP `wsp_task_scale`：任务向量按 λ / 层 / 行 / 块缩放（从 mcp_task.rs 拆出，控制行数）。

use super::super::{Mcp, err};
use crate::{Patch, to_wsp, wire};
use serde_json::{Value, json};

mod block_size;
mod maps;
mod precheck;
mod shape;
use precheck::{parse, precheck, raw};

#[rustfmt::skip]
pub(crate) fn task_scale(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let lambdas = precheck(args)?;
    let oracle = mc.optional_oracle(args)?;
    let maps::Maps { row_map, block_map, row_patterns, block_patterns } = maps::parse(args)?;
    let base = mc.load_key(args, "base")?;
    let lambda = args.get("lambda").and_then(Value::as_f64).map(|v| v as f32);
    let layer_raw = raw(args, "layer_lambdas");
    let row_raw = raw(args, "row_lambdas");
    let block_raw = raw(args, "block_lambdas");
    let dims: Vec<(usize, usize)> = base
        .layers()
        .iter()
        .map(|layer| (layer.rows(), layer.cols()))
        .collect();
    shape::check(args, &base, &dims)?;
    let tuned = mc.parse_text(
        args.get("tuned")
            .and_then(Value::as_str)
            .ok_or("需要 tuned")?,
    )?;
    if let Some(layer_raw) = layer_raw {
        let layer_lambdas = parse(layer_raw, "layer_lambdas")?;
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_layers(&vector, &layer_lambdas).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        let patch = Patch::diff(&base, &net).map_err(err)?;
        let mut row = json!({
            "layer_lambdas": layer_lambdas,
            "summary": wire::net_summary(&net),
            "patch": wire::patch_to_value(&patch),
            "cost": wire::cost_to_value(&patch.cost(&base)),
            "artifact": to_wsp(&net),
        });
        if let Some(oracle) = &oracle {
            row["verify"] = wire::metrics_value(&net, oracle).map_err(err)?;
        }
        return Ok(row);
    }
    if let Some(row_map) = row_map {
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_rows_map(&vector, &row_map).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        let patch = Patch::diff(&base, &net).map_err(err)?;
        let map_value: serde_json::Map<String, Value> = row_map
            .iter()
            .map(|((layer, row), value)| (format!("{layer}:{row}"), json!(value)))
            .collect();
        let mut row = json!({
            "row_lambdas_map": map_value,
            "summary": wire::net_summary(&net),
            "patch": wire::patch_to_value(&patch),
            "cost": wire::cost_to_value(&patch.cost(&base)),
            "artifact": to_wsp(&net),
        });
        if let Some(oracle) = &oracle {
            row["verify"] = wire::metrics_value(&net, oracle).map_err(err)?;
        }
        return Ok(row);
    }
    if let Some(block_map) = block_map {
        let block_size = block_size::check(args, true)?.ok_or("block_size 需要正整数")?;
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled =
            crate::scale::scale_task_blocks_map(&vector, &block_map, block_size).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        let patch = Patch::diff(&base, &net).map_err(err)?;
        let map_value: serde_json::Map<String, Value> = block_map
            .iter()
            .map(|((layer, row, unit), value)| (format!("{layer}:{row}:{unit}"), json!(value)))
            .collect();
        let mut row = json!({
            "block_lambdas_map": map_value,
            "block_size": block_size,
            "summary": wire::net_summary(&net),
            "patch": wire::patch_to_value(&patch),
            "cost": wire::cost_to_value(&patch.cost(&base)),
            "artifact": to_wsp(&net),
        });
        if let Some(oracle) = &oracle {
            row["verify"] = wire::metrics_value(&net, oracle).map_err(err)?;
        }
        return Ok(row);
    }
    if let Some(patterns) = row_patterns {
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_rows_patterns(&vector, &patterns).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        let patch = Patch::diff(&base, &net).map_err(err)?;
        let map_value: serde_json::Map<String, Value> = patterns
            .iter()
            .map(|pattern| (render_pattern(&pattern.parts), json!(pattern.lambda)))
            .collect();
        let mut row = json!({
            "row_lambdas_patterns": map_value,
            "summary": wire::net_summary(&net),
            "patch": wire::patch_to_value(&patch),
            "cost": wire::cost_to_value(&patch.cost(&base)),
            "artifact": to_wsp(&net),
        });
        if let Some(oracle) = &oracle {
            row["verify"] = wire::metrics_value(&net, oracle).map_err(err)?;
        }
        return Ok(row);
    }
    if let Some(patterns) = block_patterns {
        let block_size = block_size::check(args, true)?.ok_or("block_size 需要正整数")?;
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_blocks_patterns(&vector, &patterns, block_size)
            .map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        let patch = Patch::diff(&base, &net).map_err(err)?;
        let map_value: serde_json::Map<String, Value> = patterns
            .iter()
            .map(|pattern| (render_pattern(&pattern.parts), json!(pattern.lambda)))
            .collect();
        let mut row = json!({
            "block_lambdas_patterns": map_value,
            "block_size": block_size,
            "summary": wire::net_summary(&net),
            "patch": wire::patch_to_value(&patch),
            "cost": wire::cost_to_value(&patch.cost(&base)),
            "artifact": to_wsp(&net),
        });
        if let Some(oracle) = &oracle {
            row["verify"] = wire::metrics_value(&net, oracle).map_err(err)?;
        }
        return Ok(row);
    }
    if let Some(row_raw) = row_raw {
        let row_lambdas = parse(row_raw, "row_lambdas")?;
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_rows(&vector, &row_lambdas, &dims).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        let patch = Patch::diff(&base, &net).map_err(err)?;
        let mut row = json!({
            "row_lambdas": row_lambdas,
            "summary": wire::net_summary(&net),
            "patch": wire::patch_to_value(&patch),
            "cost": wire::cost_to_value(&patch.cost(&base)),
            "artifact": to_wsp(&net),
        });
        if let Some(oracle) = &oracle {
            row["verify"] = wire::metrics_value(&net, oracle).map_err(err)?;
        }
        return Ok(row);
    }
    if let Some(block_raw) = block_raw {
        let block_size = block_size::check(args, true)?.ok_or("block_size 需要正整数")?;
        let block_lambdas = parse(block_raw, "block_lambdas")?;
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_blocks(&vector, &block_lambdas, &dims, block_size)
            .map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        let patch = Patch::diff(&base, &net).map_err(err)?;
        let mut row = json!({
            "block_lambdas": block_lambdas,
            "block_size": block_size,
            "summary": wire::net_summary(&net),
            "patch": wire::patch_to_value(&patch),
            "cost": wire::cost_to_value(&patch.cost(&base)),
            "artifact": to_wsp(&net),
        });
        if let Some(oracle) = &oracle {
            row["verify"] = wire::metrics_value(&net, oracle).map_err(err)?;
        }
        return Ok(row);
    }
    let values = match lambdas {
        Some(values) => values,
        None => vec![lambda.ok_or("需要 lambda 或 lambdas")?],
    };
    crate::scale::guard::check_scan_batch(&base, values.len()).map_err(err)?;
    let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
    let mut results = Vec::new();
    let mut single: Option<crate::Net> = None;
    for lambda in values {
        let scaled = crate::scale::scale_task(&vector, lambda).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        let patch = Patch::diff(&base, &net).map_err(err)?;
        let mut row = json!({
            "lambda": lambda,
            "summary": wire::net_summary(&net),
            "patch": wire::patch_to_value(&patch),
            "cost": wire::cost_to_value(&patch.cost(&base)),
        });
        if let Some(oracle) = &oracle {
            row["verify"] = wire::metrics_value(&net, oracle).map_err(err)?;
        }
        results.push(row);
        single = Some(net);
    }
    if results.len() == 1 {
        let net = single.expect("single result");
        let mut out = results.pop().expect("single row");
        out["artifact"] = json!(to_wsp(&net));
        Ok(out)
    } else {
        let lambdas: Vec<serde_json::Value> =
            results.iter().map(|row| row["lambda"].clone()).collect();
        Ok(json!({"lambdas": lambdas, "results": results}))
    }
}

fn render_pattern(parts: &[crate::scale::UnitPart]) -> String {
    parts
        .iter()
        .map(|part| match part {
            crate::scale::UnitPart::Any => "*".to_string(),
            crate::scale::UnitPart::Ranges(ranges) => ranges
                .iter()
                .map(|range| {
                    if range.start() == range.end() {
                        range.start().to_string()
                    } else {
                        format!("{}-{}", range.start(), range.end())
                    }
                })
                .collect::<Vec<_>>()
                .join("|"),
        })
        .collect::<Vec<_>>()
        .join(":")
}
