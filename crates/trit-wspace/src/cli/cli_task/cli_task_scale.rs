//! CLI `task-scale`：任务向量按 λ / 层 / 行 / 块缩放（从 `cli_task.rs` 拆出，控制单文件行数）。

use serde_json::{Value, json};

use crate::edit::Patch;
use crate::{to_wsp, wire};

use super::super::{
    emit, err, load_net, load_oracle, no_double_stdin, parse, req_f32, req_usize, write_out,
};

pub(crate) fn task_scale(args: &[String]) -> Result<(), String> {
    let parsed = parse(args, &[])?;
    if parsed.positional.len() != 2 {
        return Err(
            "用法：trit-wspace task-scale <base|-> <tuned|-> (--lambda L | --lambdas L,L... | --layer-lambdas L0,L1... | --row-lambdas L... | --block-lambdas L... --block-size N) [--oracle <json|->] [--out <path>]"
                .into(),
        );
    }
    let mut sources = vec![parsed.positional[0].as_str(), parsed.positional[1].as_str()];
    if let Some(oracle) = parsed.values.get("oracle") {
        sources.push(oracle.as_str());
    }
    no_double_stdin(&sources)?;
    let lambda = if parsed.values.contains_key("lambda") {
        Some(req_f32(&parsed, "lambda")?)
    } else {
        None
    };
    let lambdas = parsed
        .values
        .get("lambdas")
        .map(|raw| parse_lambdas(raw))
        .transpose()?;
    let layer_lambdas = parsed
        .values
        .get("layer-lambdas")
        .map(|raw| parse_lambdas(raw))
        .transpose()?;
    let row_lambdas = parsed
        .values
        .get("row-lambdas")
        .map(|raw| parse_lambdas(raw))
        .transpose()?;
    let block_lambdas = parsed
        .values
        .get("block-lambdas")
        .map(|raw| parse_lambdas(raw))
        .transpose()?;
    let selector_keys = [
        "lambda",
        "lambdas",
        "layer-lambdas",
        "row-lambdas",
        "block-lambdas",
        "row-lambdas-file",
        "block-lambdas-file",
        "row-lambdas-patterns",
        "block-lambdas-patterns",
    ];
    if selector_keys
        .iter()
        .filter(|key| parsed.values.contains_key(**key))
        .count()
        > 1
    {
        return Err(
            "--lambda/--lambdas/--layer-lambdas/--row-lambdas/--block-lambdas 只能给一个".into(),
        );
    }
    let block_selector = [
        "block-lambdas",
        "block-lambdas-file",
        "block-lambdas-patterns",
    ]
    .iter()
    .any(|key| parsed.values.contains_key(*key));
    let block_size = if block_selector {
        let size = req_usize(&parsed, "block-size")?;
        if size == 0 {
            return Err("--block-size 需要正整数".into());
        }
        size
    } else {
        0
    };
    let row_map = parsed
        .values
        .get("row-lambdas-file")
        .map(|path| read_json(path).and_then(|raw| parse_row_map(&raw)))
        .transpose()?;
    let block_map = parsed
        .values
        .get("block-lambdas-file")
        .map(|path| read_json(path).and_then(|raw| parse_block_map(&raw)))
        .transpose()?;
    let row_patterns = parsed
        .values
        .get("row-lambdas-patterns")
        .map(|path| {
            read_json(path).and_then(|raw| parse_unit_patterns(&raw, 2, "--row-lambdas-patterns"))
        })
        .transpose()?;
    let block_patterns = parsed
        .values
        .get("block-lambdas-patterns")
        .map(|path| {
            read_json(path).and_then(|raw| parse_unit_patterns(&raw, 3, "--block-lambdas-patterns"))
        })
        .transpose()?;
    let base = load_net(&parsed.positional[0])?;
    let tuned = load_net(&parsed.positional[1])?;
    let oracle = parsed
        .values
        .get("oracle")
        .map(|path| load_oracle(path))
        .transpose()?;
    let dims: Vec<(usize, usize)> = base
        .layers()
        .iter()
        .map(|layer| (layer.rows(), layer.cols()))
        .collect();
    if let Some(layer_lambdas) = layer_lambdas {
        if layer_lambdas.len() != base.layers().len() {
            return Err(format!(
                "--layer-lambdas 需要 {} 个（每层一个），得到 {}",
                base.layers().len(),
                layer_lambdas.len()
            ));
        }
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_layers(&vector, &layer_lambdas).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        write_out(&parsed, &net)?;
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
        return emit(&row);
    }
    if let Some(row_lambdas) = row_lambdas {
        let total: usize = dims.iter().map(|(rows, _)| *rows).sum();
        if row_lambdas.len() != total {
            return Err(format!(
                "--row-lambdas 需要 {total} 个（每行一个），得到 {}",
                row_lambdas.len()
            ));
        }
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_rows(&vector, &row_lambdas, &dims).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        write_out(&parsed, &net)?;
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
        return emit(&row);
    }
    if let Some(row_map) = row_map {
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_rows_map(&vector, &row_map).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        write_out(&parsed, &net)?;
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
        return emit(&row);
    }
    if let Some(block_map) = block_map {
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled =
            crate::scale::scale_task_blocks_map(&vector, &block_map, block_size).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        write_out(&parsed, &net)?;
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
        return emit(&row);
    }
    if let Some(patterns) = row_patterns {
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_rows_patterns(&vector, &patterns).map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        write_out(&parsed, &net)?;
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
        return emit(&row);
    }
    if let Some(patterns) = block_patterns {
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_blocks_patterns(&vector, &patterns, block_size)
            .map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        write_out(&parsed, &net)?;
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
        return emit(&row);
    }
    if let Some(block_lambdas) = block_lambdas {
        let total: usize = dims
            .iter()
            .map(|(rows, cols)| *rows * cols.div_ceil(block_size.max(1)))
            .sum();
        if block_lambdas.len() != total {
            return Err(format!(
                "--block-lambdas 需要 {total} 个（每块一个），得到 {}",
                block_lambdas.len()
            ));
        }
        let vector = crate::task::TaskVector::between(&base, &tuned).map_err(err)?;
        let scaled = crate::scale::scale_task_blocks(&vector, &block_lambdas, &dims, block_size)
            .map_err(err)?;
        let net = scaled.apply(&base).map_err(err)?;
        write_out(&parsed, &net)?;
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
        return emit(&row);
    }
    let values = match lambdas {
        Some(values) => values,
        None => vec![lambda.ok_or("需要 --lambda 或 --lambdas")?],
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
        write_out(&parsed, &net)?;
        let mut out = results.pop().expect("single row");
        out["artifact"] = json!(to_wsp(&net));
        emit(&out)
    } else {
        let lambdas: Vec<serde_json::Value> =
            results.iter().map(|row| row["lambda"].clone()).collect();
        emit(&json!({"lambdas": lambdas, "results": results}))
    }
}

pub(crate) fn parse_lambdas(raw: &str) -> Result<Vec<f32>, String> {
    if raw.is_empty() {
        return Err("--lambdas 不能为空".into());
    }
    raw.split(',')
        .map(|part| {
            part.trim()
                .parse::<f32>()
                .map_err(|_| format!("--lambdas 需要逗号分隔的数字，得到 `{part}`"))
        })
        .collect()
}

fn read_json(path: &str) -> Result<String, String> {
    if path == "-" {
        std::io::read_to_string(std::io::stdin()).map_err(|error| error.to_string())
    } else {
        std::fs::read_to_string(path).map_err(|error| format!("{path}: {error}"))
    }
}

fn parse_row_map(raw: &str) -> Result<std::collections::BTreeMap<(usize, usize), f32>, String> {
    let value: Value = serde_json::from_str(raw)
        .map_err(|error| format!("--row-lambdas-file 需要 JSON 对象: {error}"))?;
    let object = value
        .as_object()
        .ok_or("--row-lambdas-file 需要 JSON 对象")?;
    crate::scale::selectors::parse_row_map(object)
}

fn parse_block_map(
    raw: &str,
) -> Result<std::collections::BTreeMap<(usize, usize, usize), f32>, String> {
    let value: Value = serde_json::from_str(raw)
        .map_err(|error| format!("--block-lambdas-file 需要 JSON 对象: {error}"))?;
    let object = value
        .as_object()
        .ok_or("--block-lambdas-file 需要 JSON 对象")?;
    crate::scale::selectors::parse_block_map(object)
}

fn parse_unit_patterns(
    raw: &str,
    arity: usize,
    flag: &str,
) -> Result<Vec<crate::scale::UnitPattern>, String> {
    let value: Value =
        serde_json::from_str(raw).map_err(|error| format!("{flag} 需要 JSON 对象: {error}"))?;
    let object = value
        .as_object()
        .ok_or_else(|| format!("{flag} 需要 JSON 对象"))?;
    crate::scale::selectors::parse_unit_patterns(object, arity)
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
