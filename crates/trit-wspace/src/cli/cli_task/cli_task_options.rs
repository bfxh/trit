//! CLI `task-merge` 参数解析与前置校验：在装载基座/任务/oracle 前完成。

use crate::dare;
use crate::tune::{TuneMerge, TuneMetric};

use super::super::{Parsed, err, opt_u64, opt_usize};
use super::cli_task_trim::TrimChoice;

pub(super) struct TuningOptions {
    pub(super) rounds: usize,
    pub(super) metric_name: String,
    pub(super) metric: TuneMetric,
    pub(super) grid: Vec<f32>,
    pub(super) merge: TuneMerge,
    pub(super) merge_label: &'static str,
}

pub(super) struct MergeOptions {
    pub(super) dare_rate: Option<f32>,
    pub(super) dare_per_task: Option<f32>,
    pub(super) dare_seed: u64,
    pub(super) trim: TrimChoice,
    pub(super) weights: Option<Vec<f32>>,
    pub(super) tuning: Option<TuningOptions>,
}

fn parse_rate(parsed: &Parsed, name: &str) -> Result<Option<f32>, String> {
    let Some(raw) = parsed.values.get(name) else {
        return Ok(None);
    };
    let rate = raw
        .parse::<f32>()
        .map_err(|_| format!("--{name} 需要数字"))?;
    dare::check_rate(rate).map_err(err)?;
    Ok(Some(rate))
}

fn parse_weights(raw: &str, flag: &str) -> Result<Vec<f32>, String> {
    if raw.is_empty() {
        return Err(format!("{flag} 不能为空"));
    }
    raw.split(',')
        .map(|part| {
            part.trim()
                .parse::<f32>()
                .map_err(|_| format!("{flag} 需要逗号分隔的数字，得到 `{part}`"))
        })
        .collect()
}

pub(super) fn parse(
    parsed: &Parsed,
    task_count: usize,
    oracle_path: Option<&str>,
) -> Result<MergeOptions, String> {
    let dare_rate = parse_rate(parsed, "dare-rate")?;
    let dare_per_task = parse_rate(parsed, "dare-per-task")?;
    if dare_rate.is_some() && dare_per_task.is_some() {
        return Err("--dare-rate 与 --dare-per-task 只能给一个".into());
    }
    let dare_seed = opt_u64(parsed, "dare-seed", 0)?;
    let trim = TrimChoice::parse(parsed, dare_rate.is_some() || dare_per_task.is_some())?;
    let weights_raw = parsed
        .values
        .get("weight")
        .map(|raw| parse_weights(raw, "--weight"))
        .transpose()?;
    let tune_weights = parsed.switches.contains("tune-weights");
    if tune_weights {
        if oracle_path.is_none() {
            return Err("--tune-weights 需要 --oracle".into());
        }
        if weights_raw.is_some() {
            return Err("--tune-weights 与 --weight 只能给一个".into());
        }
    }
    let tuning = if tune_weights {
        let rounds = opt_usize(parsed, "tune-rounds", 1)?;
        let metric_name = parsed
            .values
            .get("tune-metric")
            .map_or("exact", String::as_str)
            .to_string();
        let metric = match metric_name.as_str() {
            "exact" => TuneMetric::Exact,
            "hamming" => TuneMetric::Hamming,
            "argmax" => TuneMetric::Argmax,
            "readout" => TuneMetric::Readout,
            other => {
                return Err(format!(
                    "--tune-metric 只支持 exact / hamming / argmax / readout，得到 `{other}`"
                ));
            }
        };
        let grid = parsed
            .values
            .get("tune-grid")
            .map(|raw| parse_weights(raw, "--tune-grid"))
            .transpose()?
            .unwrap_or_else(|| crate::tune::DEFAULT_TUNE_GRID.to_vec());
        crate::tune::validate_grid(&grid).map_err(err)?;
        let merge = if parsed.switches.contains("tune-with-dare") {
            match (dare_rate, dare_per_task) {
                (Some(rate), None) => TuneMerge::Dare {
                    rate,
                    seed: dare_seed,
                },
                (None, Some(rate)) => TuneMerge::PerTaskDare {
                    rate,
                    seed: dare_seed,
                },
                _ => return Err("--tune-with-dare 需要 --dare-rate 或 --dare-per-task".into()),
            }
        } else {
            TuneMerge::Plain
        };
        let merge_label = match merge {
            TuneMerge::Plain => "plain",
            TuneMerge::Dare { .. } => "dare",
            TuneMerge::PerTaskDare { .. } => "per-task-dare",
        };
        Some(TuningOptions {
            rounds,
            metric_name,
            metric,
            grid,
            merge,
            merge_label,
        })
    } else {
        None
    };
    let weights = if tuning.is_none() {
        let Some(weights) = weights_raw else {
            return Ok(MergeOptions {
                dare_rate,
                dare_per_task,
                dare_seed,
                trim,
                weights: None,
                tuning,
            });
        };
        crate::task_merge::validate_weights(task_count, &weights).map_err(err)?;
        Some(weights)
    } else {
        None
    };
    Ok(MergeOptions {
        dare_rate,
        dare_per_task,
        dare_seed,
        trim,
        weights,
        tuning,
    })
}
