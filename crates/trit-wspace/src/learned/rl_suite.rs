//! 跨任务强化学习提议器：把多步 REINFORCE 策略从“单工件测试时训练”升级为
//! “训练任务集共享一套 16 维策略，再在未见任务上评测”。
//!
//! 任务表示为 `(Net, Oracle)` 对；训练时按回合轮转任务集，梯度写入同一份
//! [`RlPolicy`]，每一步奖励仍由真实 `Oracle::loss` 计算。评测接口只调用
//! [`super::rl::plan_rl`] 的贪心展开，不修改任务网络或 oracle。

use serde_json::{Value, json};

use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

use super::guard;
use super::rl::{self, BASELINE_DECAY, RlConfig, RlPolicy, RlRng};

/// 一个 RL 编辑任务：待修网络 + 任务 oracle。
#[derive(Clone, Debug)]
pub struct RlTask {
    /// 任务名（报告与日志用）。
    pub name: String,
    /// 待编辑的三值网络。
    pub net: Net,
    /// 行为判定 oracle。
    pub oracle: Oracle,
}

impl RlTask {
    /// 用名字和 `(Net, Oracle)` 构造任务。
    pub fn new(name: impl Into<String>, net: Net, oracle: Oracle) -> Self {
        Self {
            name: name.into(),
            net,
            oracle,
        }
    }
}

/// 单个任务的贪心评测结果。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RlTaskEval {
    /// 任务名。
    pub name: String,
    /// 评测前失配数。
    pub initial_loss: usize,
    /// 贪心计划结束后的失配数。
    pub after_loss: usize,
    /// 是否修到零失配。
    pub fixed: bool,
    /// 实际使用的步数。
    pub steps: usize,
}

impl RlTaskEval {
    /// → JSON。
    #[must_use]
    pub fn to_json(&self) -> Value {
        json!({
            "name": self.name,
            "initial_loss": self.initial_loss,
            "after_loss": self.after_loss,
            "fixed": self.fixed,
            "steps": self.steps,
        })
    }
}

/// 跨任务训练报告。
#[derive(Clone, Debug, PartialEq)]
pub struct RlSuiteReport {
    /// 训练任务数。
    pub tasks: usize,
    /// 总训练回合数（跨全部任务合计）。
    pub episodes: usize,
    /// 修到零失配的回合数。
    pub success_episodes: usize,
    /// 平均回合回报。
    pub mean_return: f32,
    /// 平均实际步数。
    pub mean_steps: f32,
    /// 训练结束时的回报基线。
    pub baseline: f32,
    /// 训练任务评测前失配总数。
    pub train_before_loss: usize,
    /// 训练任务评测后失配总数。
    pub train_after_loss: usize,
    /// 训练任务中修到零失配的任务数。
    pub train_fixed: usize,
    /// 每个训练任务的评测明细。
    pub train: Vec<RlTaskEval>,
}

impl RlSuiteReport {
    /// → JSON。
    #[must_use]
    pub fn to_json(&self) -> Value {
        json!({
            "tasks": self.tasks,
            "episodes": self.episodes,
            "success_episodes": self.success_episodes,
            "success_rate": if self.episodes == 0 {
                0.0
            } else {
                self.success_episodes as f64 / self.episodes as f64
            },
            "mean_return": self.mean_return,
            "mean_steps": self.mean_steps,
            "baseline": self.baseline,
            "train": {
                "before_loss": self.train_before_loss,
                "after_loss": self.train_after_loss,
                "fixed": self.train_fixed,
                "evaluations": self.train.iter().map(RlTaskEval::to_json).collect::<Vec<_>>(),
            },
        })
    }
}

/// 在 `tasks` 上训练一套共享策略（总回合数取 `config.episodes`，按任务轮转）。
///
/// 返回共享策略与训练任务上的评测报告；`config.horizon` 同时用于训练与贪心评测。
pub fn train_rl_suite(tasks: &[RlTask], config: &RlConfig) -> Result<(RlPolicy, RlSuiteReport)> {
    config.check()?;
    if tasks.is_empty() {
        return Err(Error::Wire("跨任务 RL 至少需要一个训练任务".into()));
    }
    let mut initial_losses = Vec::with_capacity(tasks.len());
    for task in tasks {
        guard::check_output(&task.net, &task.oracle, "跨任务强化学习提议")?;
        let loss = task.oracle.loss(&task.net)?;
        if loss == 0 {
            return Err(Error::Wire(format!(
                "训练任务 `{}` 已经精确，不需要 RL 提议",
                task.name
            )));
        }
        initial_losses.push(loss);
    }
    let mut policy = RlPolicy::zeros(config);
    let mut rng = RlRng::new(config.seed);
    let mut baseline = 0.0f64;
    let mut total_return = 0.0f64;
    let mut total_steps = 0usize;
    let mut success_episodes = 0usize;
    for episode in 0..config.episodes {
        let task = &tasks[episode % tasks.len()];
        let rollout = rl::rollout_episode(&task.net, &task.oracle, &policy, config, &mut rng)?;
        if rollout.success {
            success_episodes += 1;
        }
        total_return += f64::from(rollout.return_total);
        total_steps += rollout.steps.len();
        rl::update_policy(&mut policy, &rollout.steps, baseline, config);
        baseline =
            BASELINE_DECAY * baseline + (1.0 - BASELINE_DECAY) * f64::from(rollout.return_total);
    }
    policy.baseline = baseline as f32;
    let train = evaluate_rl_tasks(tasks, &policy, config.horizon)?;
    let train_before_loss = initial_losses.iter().sum();
    let train_after_loss = train.iter().map(|eval| eval.after_loss).sum();
    let train_fixed = train.iter().filter(|eval| eval.fixed).count();
    let report = RlSuiteReport {
        tasks: tasks.len(),
        episodes: config.episodes,
        success_episodes,
        mean_return: (total_return / config.episodes as f64) as f32,
        mean_steps: total_steps as f32 / config.episodes as f32,
        baseline: baseline as f32,
        train_before_loss,
        train_after_loss,
        train_fixed,
        train,
    };
    Ok((policy, report))
}

/// 用给定策略在 `tasks` 上逐个贪心展开并记录真实失配变化。
pub fn evaluate_rl_tasks(
    tasks: &[RlTask],
    policy: &RlPolicy,
    horizon: usize,
) -> Result<Vec<RlTaskEval>> {
    if tasks.is_empty() {
        return Err(Error::Wire("跨任务 RL 评测至少需要一个任务".into()));
    }
    let mut evals = Vec::with_capacity(tasks.len());
    for task in tasks {
        let initial_loss = task.oracle.loss(&task.net)?;
        let plan = rl::plan_rl(&task.net, &task.oracle, policy, horizon)?;
        evals.push(RlTaskEval {
            name: task.name.clone(),
            initial_loss,
            after_loss: plan.after_loss,
            fixed: plan.fixed(),
            steps: plan.steps.len(),
        });
    }
    Ok(evals)
}
