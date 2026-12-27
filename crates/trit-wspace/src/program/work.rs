//! 脚本执行的平铺步骤数与累计评估工作量护栏（拆自 `program/traits.rs`，守住模块预算）。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Oracle;

use super::{Kind, Script};

const MAX_SCRIPT_WORK: u128 = 100_000_000;

pub(crate) fn check_work(script: &Script, net: &Net, oracle: &Oracle) -> Result<()> {
    let per_sample = (net.input_dim() as u128)
        .saturating_add(net.output_dim() as u128)
        .saturating_add(net.trit_count() as u128);
    let per_eval = (oracle.len() as u128).saturating_mul(per_sample);
    let mut evals = 0_u128;
    let mut patches = 0_u128;
    let mut stack = vec![script];
    while let Some(node) = stack.pop() {
        match &node.kind {
            Kind::Step(program) => {
                evals = evals.saturating_add(3);
                let cost = program.patch().cost(net);
                let touched = (cost.touched as u128).max(cost.edits as u128);
                patches = patches.saturating_add(touched);
            }
            Kind::Sequence { steps, .. } => {
                evals = evals.saturating_add(1);
                stack.extend(steps.iter());
            }
            Kind::When {
                then, otherwise, ..
            } => {
                evals = evals.saturating_add(2);
                stack.push(then);
                if let Some(other) = otherwise {
                    stack.push(other);
                }
            }
        }
    }
    let work = evals.saturating_mul(per_eval).saturating_add(patches);
    if work > MAX_SCRIPT_WORK {
        return Err(Error::Wire(format!(
            "脚本执行估计工作量 {work} 超过上限 {MAX_SCRIPT_WORK}（行为评估 {evals} 次，补丁工作量 {patches}）"
        )));
    }
    Ok(())
}
