//! CLI `train-rl-proposer` / `propose-rl`：REINFORCE 多步编辑策略。

use std::fs;

use serde_json::{Value, json};

use crate::edit::Patch;
use crate::learned::rl::{self, RlConfig, RlPlan, RlPolicy};
use crate::wire;

use super::{
    atomic_write, emit, err, load_net, load_oracle, no_double_stdin, one, opt_u64, opt_usize,
    parse, value,
};

fn f32_arg(parsed: &super::Parsed, name: &str, default: f32) -> Result<f32, String> {
    parsed.values.get(name).map_or(Ok(default), |raw| {
        raw.parse::<f32>()
            .map_err(|_| format!("--{name} 需要数字，得到 `{raw}`"))
    })
}

fn plan_to_value(plan: &RlPlan) -> Value {
    let steps: Vec<Value> = plan
        .steps
        .iter()
        .enumerate()
        .map(|(index, step)| {
            json!({
                "step": index + 1,
                "edit": wire::edit_to_value(&step.edit),
                "score": step.score,
                "before_loss": step.before_loss,
                "after_loss": step.after_loss,
                "gain": step.before_loss as isize - step.after_loss as isize,
            })
        })
        .collect();
    json!({
        "before_loss": plan.before_loss,
        "after_loss": plan.after_loss,
        "fixed": plan.fixed(),
        "steps": steps,
    })
}

fn plan_summary(plan: &RlPlan) -> Value {
    json!({
        "before_loss": plan.before_loss,
        "after_loss": plan.after_loss,
        "fixed": plan.fixed(),
        "used_steps": plan.steps.len(),
    })
}

pub(super) fn train_rl_proposer(args: &[String]) -> Result<(), String> {
    let parsed = parse(args, &[])?;
    let path = one(
        &parsed,
        "train-rl-proposer <artifact|-> --oracle <json|-> --out <model.json>",
    )?;
    let oracle_path = value(&parsed, "oracle")?;
    let out = value(&parsed, "out")?;
    no_double_stdin(&[path, oracle_path])?;
    let net = load_net(path)?;
    let oracle = load_oracle(oracle_path)?;
    let config = RlConfig {
        episodes: opt_usize(&parsed, "episodes", 2000)?,
        horizon: opt_usize(&parsed, "horizon", 3)?,
        lr: f32_arg(&parsed, "lr", 0.08)?,
        gamma: f32_arg(&parsed, "gamma", 0.95)?,
        temperature: f32_arg(&parsed, "temperature", 1.0)?,
        entropy: f32_arg(&parsed, "entropy", 0.01)?,
        step_penalty: f32_arg(&parsed, "step-penalty", 0.02)?,
        success_bonus: f32_arg(&parsed, "success-bonus", 1.0)?,
        seed: opt_u64(&parsed, "seed", 7)?,
    };
    let (policy, report) = rl::train_rl(&net, &oracle, &config).map_err(err)?;
    let text = serde_json::to_string_pretty(&policy.to_json())
        .map_err(|error| format!("RL 模型 JSON 序列化失败：{error}"))?;
    atomic_write(out, &text)?;
    let success_rate = if report.episodes > 0 {
        report.success_episodes as f64 / report.episodes as f64
    } else {
        0.0
    };
    emit(&json!({
        "out": out,
        "model": {
            "features": crate::learned::FEATURE_NAMES.len(),
            "episodes": policy.episodes,
            "horizon": policy.horizon,
            "lr": policy.lr,
            "gamma": policy.gamma,
            "temperature": policy.temperature,
            "entropy": policy.entropy,
        },
        "report": {
            "initial_loss": report.initial_loss,
            "episodes": report.episodes,
            "horizon": report.horizon,
            "success_episodes": report.success_episodes,
            "success_rate": success_rate,
            "mean_return": report.mean_return,
            "mean_steps": report.mean_steps,
            "baseline": report.baseline,
            "greedy_before": plan_summary(&report.greedy_before),
            "greedy_after": plan_summary(&report.greedy_after),
        },
    }))
}

pub(super) fn propose_rl(args: &[String]) -> Result<(), String> {
    let parsed = parse(args, &[])?;
    let path = one(
        &parsed,
        "propose-rl <artifact|-> --oracle <json|-> --model <model.json> [--steps N] [--out <path>]",
    )?;
    let oracle_path = value(&parsed, "oracle")?;
    let model_path = value(&parsed, "model")?;
    no_double_stdin(&[path, oracle_path])?;
    let net = load_net(path)?;
    let oracle = load_oracle(oracle_path)?;
    let text = fs::read_to_string(model_path).map_err(|error| format!("{model_path}: {error}"))?;
    let value: Value =
        serde_json::from_str(&text).map_err(|error| format!("{model_path} JSON 非法：{error}"))?;
    let policy = RlPolicy::from_json(&value).map_err(err)?;
    let steps = match parsed.values.get("steps") {
        Some(raw) => raw
            .parse::<usize>()
            .map_err(|_| format!("--steps 需要正整数，得到 `{raw}`"))?,
        None => policy.horizon,
    };
    let plan = rl::plan_rl(&net, &oracle, &policy, steps).map_err(err)?;
    if let Some(out) = parsed.values.get("out") {
        let mut edited = net.clone();
        Patch::new(plan.edits()).apply(&mut edited).map_err(err)?;
        atomic_write(out, &crate::codec::to_wsp(&edited))?;
    }
    let plan_value = plan_to_value(&plan);
    emit(&json!({
        "before_loss": plan.before_loss,
        "after_loss": plan.after_loss,
        "fixed": plan.fixed(),
        "steps": steps,
        "used_steps": plan.steps.len(),
        "model": {
            "episodes": policy.episodes,
            "horizon": policy.horizon,
            "lr": policy.lr,
            "gamma": policy.gamma,
            "temperature": policy.temperature,
            "entropy": policy.entropy,
        },
        "plan": plan_value["steps"],
    }))
}
