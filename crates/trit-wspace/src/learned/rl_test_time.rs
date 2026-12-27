//! 逐任务测试时训练 + 束搜索：先用 `train_rl` 在当前任务上训练一份策略，
//! 再用 [`super::rl_beam::plan_rl_beam`] 做策略预筛 + 真实 oracle 复核的束搜索。
//!
//! 与共享策略束搜索（训练一次、零样本迁移）互补：这里每个任务重新训练策略，
//! 换取更高的零失配率；`config.horizon` 控制训练回合的展开长度，
//! `beam.horizon` 控制推理束搜索深度，二者可以不同。

use crate::error::Result;
use crate::net::Net;
use crate::oracle::Oracle;

use super::rl::{RlConfig, RlPolicy, RlReport, train_rl};
use super::rl_beam::{RlBeamConfig, RlBeamPlan, plan_rl_beam};

/// 在当前任务上训练一份 RL 策略并立即做束搜索规划。
///
/// 返回训练后的策略、训练报告（含贪心前后计划）与束搜索计划；训练和搜索都不修改
/// 调用方网络。`beam` 配置在训练前先校验，避免非法配置浪费训练回合。
pub fn train_and_plan_rl_beam(
    net: &Net,
    oracle: &Oracle,
    config: &RlConfig,
    beam: &RlBeamConfig,
) -> Result<(RlPolicy, RlReport, RlBeamPlan)> {
    beam.check()?;
    let (policy, report) = train_rl(net, oracle, config)?;
    let plan = plan_rl_beam(net, oracle, &policy, beam)?;
    Ok((policy, report, plan))
}
