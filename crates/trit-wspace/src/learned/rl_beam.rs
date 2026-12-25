//! 束搜索 RL 规划器：策略打分只做候选预筛（代理加速），真正留下的子节点仍由
//! `Oracle::loss` 实测排序，最终返回一条可逐条复核的最优路径。
//!
//! 与 [`super::rl::plan_rl`] 的贪心展开相比，本模块每层保留 `beam_width` 条状态、
//! 每个状态只把策略打分最高的 `expand` 个候选交给 oracle 复核；当
//! `beam_width = 1, expand = 1` 时退化为一旁路贪心。所有状态都是 `Net` 克隆，
//! 不会修改调用方网络。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

use super::features::FeatureTable;
use super::guard;
use super::rl::{MAX_HORIZON, RlPlan, RlPolicy, RlStep, eligible_candidates};

/// 束搜索允许的最大束宽。
pub const MAX_BEAM_WIDTH: usize = 64;
/// 每个束节点每层允许送入 oracle 复核的最大候选数。
pub const MAX_EXPAND: usize = 256;

/// 束搜索规划配置。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RlBeamConfig {
    /// 最多编辑步数，必须在 `1..=32`。
    pub horizon: usize,
    /// 每层保留的束宽，必须在 `1..=64`。
    pub beam_width: usize,
    /// 每个束节点每层按策略分数预筛后交给 oracle 的候选数，必须在 `1..=256`。
    pub expand: usize,
}

impl Default for RlBeamConfig {
    fn default() -> Self {
        Self {
            horizon: 3,
            beam_width: 4,
            expand: 8,
        }
    }
}

impl RlBeamConfig {
    pub(crate) fn check(&self) -> Result<()> {
        if self.horizon == 0 || self.horizon > MAX_HORIZON {
            return Err(Error::Wire(format!(
                "RL 束搜索 horizon 必须在 1..={MAX_HORIZON}，得到 {}",
                self.horizon
            )));
        }
        if self.beam_width == 0 || self.beam_width > MAX_BEAM_WIDTH {
            return Err(Error::Wire(format!(
                "RL 束搜索 beam_width 必须在 1..={MAX_BEAM_WIDTH}，得到 {}",
                self.beam_width
            )));
        }
        if self.expand == 0 || self.expand > MAX_EXPAND {
            return Err(Error::Wire(format!(
                "RL 束搜索 expand 必须在 1..={MAX_EXPAND}，得到 {}",
                self.expand
            )));
        }
        Ok(())
    }
}

/// 束搜索规划结果：最优路径 + 搜索开销计数。
#[derive(Clone, Debug, PartialEq)]
pub struct RlBeamPlan {
    /// 最优路径（与 greedy [`RlPlan`] 同口径，可直接重放）。
    pub plan: RlPlan,
    /// 实际送入 oracle 复核的候选总数。
    pub expanded: usize,
    /// 搜索期间调用 `Oracle::loss` 的次数（含初始失配读取）。
    pub oracle_calls: usize,
    /// 使用的束宽。
    pub beam_width: usize,
}

#[derive(Clone)]
struct Node {
    net: Net,
    used: Vec<crate::edit::Edit>,
    loss: usize,
    steps: Vec<RlStep>,
    policy_sum: f64,
}

/// 用策略打分做代理预筛、用真实 oracle 排序的束搜索规划。
pub fn plan_rl_beam(
    net: &Net,
    oracle: &Oracle,
    policy: &RlPolicy,
    config: &RlBeamConfig,
) -> Result<RlBeamPlan> {
    config.check()?;
    guard::check_output(net, oracle, "强化学习束搜索提议")?;
    let before_loss = oracle.loss(net)?;
    let mut oracle_calls = 1usize;
    let mut expanded = 0usize;
    let mut beam = vec![Node {
        net: net.clone(),
        used: Vec::new(),
        loss: before_loss,
        steps: Vec::new(),
        policy_sum: 0.0,
    }];
    if before_loss > 0 {
        'layers: for _ in 0..config.horizon {
            let mut children: Vec<Node> = Vec::new();
            let mut active = false;
            for node in &beam {
                if node.loss == 0 {
                    children.push(node.clone());
                    continue;
                }
                let candidates = eligible_candidates(&node.net, &node.used);
                if candidates.is_empty() {
                    children.push(node.clone());
                    continue;
                }
                active = true;
                let table =
                    FeatureTable::new(&node.net, oracle, candidates.len(), "强化学习束搜索提议")?;
                let mut ranked: Vec<(usize, f32)> = candidates
                    .iter()
                    .enumerate()
                    .map(|(index, edit)| (index, policy.score(&table.extract(edit))))
                    .collect();
                ranked.sort_by(|left, right| {
                    right
                        .1
                        .total_cmp(&left.1)
                        .then_with(|| left.0.cmp(&right.0))
                });
                for &(index, score) in ranked.iter().take(config.expand) {
                    let edit = candidates[index].clone();
                    let mut next = node.net.clone();
                    edit.apply_to(&mut next)?;
                    let after_loss = oracle.loss(&next)?;
                    oracle_calls += 1;
                    expanded += 1;
                    let mut used_steps = node.used.clone();
                    used_steps.push(edit.clone());
                    let mut steps = node.steps.clone();
                    steps.push(RlStep {
                        edit,
                        score,
                        before_loss: node.loss,
                        after_loss,
                    });
                    children.push(Node {
                        net: next,
                        used: used_steps,
                        loss: after_loss,
                        steps,
                        policy_sum: node.policy_sum + f64::from(score),
                    });
                }
            }
            if !active || children.is_empty() {
                break;
            }
            children.sort_by(|left, right| {
                left.loss
                    .cmp(&right.loss)
                    .then_with(|| right.policy_sum.total_cmp(&left.policy_sum))
                    .then_with(|| left.steps.len().cmp(&right.steps.len()))
            });
            children.truncate(config.beam_width);
            let solved = children.first().is_some_and(|node| node.loss == 0);
            beam = children;
            if solved {
                break 'layers;
            }
        }
    }
    let best = beam.into_iter().next().expect("束搜索至少保留一个初始节点");
    let plan = RlPlan {
        before_loss,
        after_loss: best.loss,
        steps: best.steps,
    };
    Ok(RlBeamPlan {
        plan,
        expanded,
        oracle_calls,
        beam_width: config.beam_width,
    })
}
