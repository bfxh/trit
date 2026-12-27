//! CLI `task-merge`：加权任务向量合并（从 `cli.rs` 拆出，控制单文件行数）。
use serde_json::json;

use crate::edit::Patch;
use crate::{task_merge, to_wsp, wire};

mod cli_task_combine;
mod cli_task_options;
mod cli_task_scale;
mod cli_task_scale_dims;
mod cli_task_trim;
pub(crate) use cli_task_combine::task_combine;
pub(crate) use cli_task_scale::{parse_lambdas, task_scale};

use super::{emit, err, load_net, load_oracle, no_double_stdin, parse, write_out};

pub(super) fn task_merge(args: &[String]) -> Result<(), String> {
    let parsed = parse(args, &["aligned", "tune-weights", "tune-with-dare"])?;
    if parsed.positional.len() < 2 {
        return Err(
            "用法：trit-wspace task-merge <base|-> <tuned|->... [--aligned] [--weight W[,W...]] [--dare-rate R|--dare-per-task R] [--dare-seed N] [--oracle <json|->] [--tune-weights [--tune-rounds N] [--tune-grid G[,G...]] [--tune-with-dare]] [--out <path>]".into(),
        );
    }
    let oracle_path = parsed.values.get("oracle").map(String::as_str);
    let mut sources: Vec<&str> = parsed.positional.iter().map(String::as_str).collect();
    if let Some(path) = oracle_path {
        sources.push(path);
    }
    no_double_stdin(&sources)?;
    let aligned = parsed.switches.contains("aligned");
    let task_count = parsed.positional.len() - 1;
    let options = cli_task_options::parse(&parsed, task_count, oracle_path)?;
    let oracle = oracle_path.map(load_oracle).transpose()?;
    let base = load_net(&parsed.positional[0])?;
    if let Some(oracle) = &oracle {
        oracle.check_arch(&base).map_err(err)?;
    }
    let mut tasks = Vec::with_capacity(task_count);
    for path in &parsed.positional[1..] {
        let tuned = load_net(path)?;
        let vector = if aligned {
            crate::task::TaskVector::between_aligned(&base, &tuned)
        } else {
            crate::task::TaskVector::between(&base, &tuned)
        };
        tasks.push(vector.map_err(err)?);
    }
    let cli_task_options::MergeOptions {
        dare_rate,
        dare_per_task,
        dare_seed,
        trim,
        mut weights,
        tuning,
    } = options;
    let mut tuning_json = None;
    if let Some(tuning_options) = tuning {
        let oracle = oracle.as_ref().ok_or("--tune-weights 需要 --oracle")?;
        let report = crate::tune::tune_task_weights_metric(
            &base,
            &tasks,
            oracle,
            tuning_options.rounds,
            tuning_options.metric,
            &tuning_options.grid,
            tuning_options.merge,
        )
        .map_err(err)?;
        weights = Some(report.weights().to_vec());
        tuning_json = Some(json!({
            "rounds": tuning_options.rounds,
            "metric": tuning_options.metric_name,
            "grid": tuning_options.grid,
            "merge": tuning_options.merge_label,
            "evaluations": report.evaluations(),
            "initial_loss": report.initial_loss(),
            "tuned_loss": report.loss(),
        }));
    }
    let ones = vec![1.0_f32; tasks.len()];
    let effective_weights = weights.as_deref().unwrap_or(&ones);
    let (merged, merge_report) = if dare_rate.is_none() && dare_per_task.is_none() {
        let (net, report) = task_merge::merge_tasks_weighted_trim_report(
            &base,
            &tasks,
            effective_weights,
            &trim.options,
        )
        .map_err(err)?;
        (net, Some(report))
    } else {
        let (net, report) = match (dare_rate, dare_per_task) {
            (Some(_), Some(_)) => return Err("--dare-rate 与 --dare-per-task 只能给一个".into()),
            (Some(rate), None) => match weights.as_deref() {
                Some(weights) => task_merge::merge_tasks_weighted_dare_report(
                    &base, &tasks, weights, rate, dare_seed,
                )
                .map_err(err)?,
                None => task_merge::merge_tasks_dare_report(&base, &tasks, rate, dare_seed)
                    .map_err(err)?,
            },
            (None, Some(rate)) => match weights.as_deref() {
                Some(weights) => task_merge::merge_tasks_weighted_per_task_dare_report(
                    &base, &tasks, weights, rate, dare_seed,
                )
                .map_err(err)?,
                None => {
                    task_merge::merge_tasks_per_task_dare_report(&base, &tasks, rate, dare_seed)
                        .map_err(err)?
                }
            },
            (None, None) => unreachable!(),
        };
        (net, Some(report))
    };
    let verify = if let Some(oracle) = oracle.as_ref() {
        Some(json!({
            "before": wire::metrics_value(&base, oracle).map_err(err)?,
            "after": wire::metrics_value(&merged, oracle).map_err(err)?,
            "before_classification": wire::classification_value(&base, oracle).map_err(err)?,
            "after_classification": wire::classification_value(&merged, oracle).map_err(err)?,
        }))
    } else {
        None
    };
    write_out(&parsed, &merged)?;
    let patch = Patch::diff(&base, &merged).map_err(err)?;
    emit(&json!({
        "tasks": tasks.len(),
        "weights": weights,
        "tuning": tuning_json,
        "merge_report": merge_report.map(|report| report.to_json()),
        "verify": verify,
        "dare_rate": dare_rate,
        "dare_per_task": dare_per_task,
        "dare_seed": dare_seed,
        "trim": trim.to_json(),
        "summary": wire::net_summary(&merged),
        "patch": wire::patch_to_value(&patch),
        "cost": wire::cost_to_value(&patch.cost(&base)),
        "artifact": to_wsp(&merged),
    }))
}
