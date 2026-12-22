//! MCP `wsp_task_merge`：任务向量合并（从 `mcp.rs` 拆出，控制单文件行数）。
use super::{Mcp, err, flag, opt_u64};
use crate::{Patch, task_merge, to_wsp, wire};
use serde_json::{Value, json};

mod combine;
mod scale;
mod task_guard;
mod tune_options;
mod weights;
pub(super) use combine::task_combine;
pub(super) use scale::task_scale;

pub(super) fn task_merge(mc: &Mcp, args: &Value) -> Result<Value, String> {
    let raws = args
        .get("tasks")
        .and_then(Value::as_array)
        .ok_or("需要 tasks 数组")?;
    task_guard::check_count(raws.len())?;
    let aligned = flag(args, "aligned");
    let dare_rate = args
        .get("dare_rate")
        .and_then(Value::as_f64)
        .map(|rate| rate as f32);
    let dare_per_task = args
        .get("dare_per_task")
        .and_then(Value::as_f64)
        .map(|rate| rate as f32);
    if dare_rate.is_some() && dare_per_task.is_some() {
        return Err("dare_rate 与 dare_per_task 只能给一个".into());
    }
    let dare_seed = opt_u64(args, "dare_seed", 0);
    let oracle = mc.optional_oracle(args)?;
    let tune_weights = flag(args, "tune_weights");
    let mut weights = weights::parse(raws, args)?;
    if tune_weights {
        if oracle.is_none() {
            return Err("tune_weights 需要 oracle".into());
        }
        if weights.is_some() {
            return Err("tune_weights 与 weights 只能给一个".into());
        }
        if flag(args, "tune_with_dare") && dare_rate.is_none() && dare_per_task.is_none() {
            return Err("tune_with_dare 需要 dare_rate 或 dare_per_task".into());
        }
    }
    let tune_options = if tune_weights {
        Some(tune_options::parse(
            args,
            flag(args, "tune_with_dare"),
            dare_rate,
            dare_per_task,
            dare_seed,
        )?)
    } else {
        None
    };
    let base = mc.load_key(args, "base")?;
    task_guard::check_batch(&base, raws.len(), aligned)?;
    let mut tasks = Vec::with_capacity(raws.len());
    for raw in raws {
        let text = raw.as_str().ok_or("tasks 必须是字符串数组")?;
        let tuned = mc.parse_text(text)?;
        let vector = if aligned {
            crate::task::TaskVector::between_aligned(&base, &tuned)
        } else {
            crate::task::TaskVector::between(&base, &tuned)
        };
        tasks.push(vector.map_err(err)?);
    }
    let mut tuning = None;
    if let Some(options) = tune_options {
        let Some(oracle_ref) = oracle.as_ref() else {
            return Err("tune_weights 需要 oracle".into());
        };
        let report = crate::tune::tune_task_weights_metric(
            &base,
            &tasks,
            oracle_ref,
            options.rounds,
            options.metric,
            &options.grid,
            options.merge,
        )
        .map_err(err)?;
        weights = Some(report.weights().to_vec());
        tuning = Some(json!({
            "rounds": options.rounds,
            "metric": options.metric_name,
            "grid": options.grid,
            "merge": options.merge_label,
            "evaluations": report.evaluations(),
            "initial_loss": report.initial_loss(),
            "tuned_loss": report.loss(),
        }));
    }
    let ones = vec![1.0_f32; tasks.len()];
    let effective_weights = weights.as_deref().unwrap_or(&ones);
    let (merged, merge_report) = if dare_rate.is_none() && dare_per_task.is_none() {
        let (net, report) =
            task_merge::merge_tasks_weighted_report(&base, &tasks, effective_weights)
                .map_err(err)?;
        (net, Some(report))
    } else {
        let (net, report) = match (dare_rate, dare_per_task) {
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
            _ => unreachable!(),
        };
        (net, Some(report))
    };
    let verify = if let Some(oracle) = oracle.as_ref() {
        let before = crate::eval::evaluate(&base, oracle).map_err(err)?;
        let after = crate::eval::evaluate(&merged, oracle).map_err(err)?;
        Some(json!({
            "before": before.metrics_value(),
            "after": after.metrics_value(),
            "before_classification": before.classification.to_value(),
            "after_classification": after.classification.to_value(),
        }))
    } else {
        None
    };
    let patch = Patch::diff(&base, &merged).map_err(err)?;
    Ok(json!({
        "tasks": tasks.len(),
        "weights": weights,
        "tuning": tuning,
        "merge_report": merge_report.map(|report| report.to_json()),
        "verify": verify,
        "dare_rate": dare_rate,
        "dare_per_task": dare_per_task,
        "dare_seed": dare_seed,
        "summary": wire::net_summary(&merged),
        "patch": wire::patch_to_value(&patch),
        "cost": wire::cost_to_value(&patch.cost(&base)),
        "artifact": to_wsp(&merged),
    }))
}
