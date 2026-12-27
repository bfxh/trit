//! `wsp_task_merge` 调权参数前置解析：在装载 base / 任务向量之前完成。

use super::super::opt_usize;
use crate::Error;
use crate::tune::{DEFAULT_TUNE_GRID, TuneMerge, TuneMetric};
use serde_json::Value;

pub(super) struct Options {
    pub rounds: usize,
    pub metric: TuneMetric,
    pub metric_name: &'static str,
    pub grid: Vec<f32>,
    pub merge: TuneMerge,
    pub merge_label: &'static str,
}

pub(super) fn parse(
    args: &Value,
    tune_with_dare: bool,
    dare_rate: Option<f32>,
    dare_per_task: Option<f32>,
    dare_seed: u64,
) -> Result<Options, String> {
    let rounds = opt_usize(args, "tune_rounds", 1);
    let name = args
        .get("tune_metric")
        .and_then(Value::as_str)
        .unwrap_or("exact");
    let (metric, metric_name) = match name {
        "exact" => (TuneMetric::Exact, "exact"),
        "hamming" => (TuneMetric::Hamming, "hamming"),
        "argmax" => (TuneMetric::Argmax, "argmax"),
        "readout" => (TuneMetric::Readout, "readout"),
        other => {
            return Err(format!(
                "tune_metric 只支持 exact / hamming / argmax / readout，得到 `{other}`"
            ));
        }
    };
    let grid = match args.get("tune_grid") {
        None | Some(Value::Null) => DEFAULT_TUNE_GRID.to_vec(),
        Some(Value::Array(items)) => {
            let mut parsed = Vec::with_capacity(items.len());
            for (index, item) in items.iter().enumerate() {
                let raw = item.as_f64().ok_or("tune_grid 必须全是数字")?;
                let value = raw as f32;
                if !value.is_finite() || value < 0.0 {
                    return Err(Error::InvalidGrid { index, value }.to_string());
                }
                parsed.push(value);
            }
            parsed
        }
        Some(_) => return Err("tune_grid 必须是数字数组".into()),
    };
    if grid.is_empty() {
        return Err(Error::Shape {
            what: "grid",
            expected: 1,
            got: 0,
        }
        .to_string());
    }
    let merge = if tune_with_dare {
        match (dare_rate, dare_per_task) {
            (Some(rate), None) => TuneMerge::Dare {
                rate,
                seed: dare_seed,
            },
            (None, Some(rate)) => TuneMerge::PerTaskDare {
                rate,
                seed: dare_seed,
            },
            _ => return Err("tune_with_dare 需要 dare_rate 或 dare_per_task".into()),
        }
    } else {
        TuneMerge::Plain
    };
    let merge_label = match merge {
        TuneMerge::Plain => "plain",
        TuneMerge::Dare { .. } => "dare",
        TuneMerge::PerTaskDare { .. } => "per-task-dare",
    };
    Ok(Options {
        rounds,
        metric,
        metric_name,
        grid,
        merge,
        merge_label,
    })
}
