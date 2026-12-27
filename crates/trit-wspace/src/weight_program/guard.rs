//! 权重程序的累计步骤与估算工作量上限：防止多条合法大步骤叠加放大克隆、写入与探针评估。

use crate::error::{Error, Result};
use crate::gauge::GaugeRule;
use crate::net::Net;

use super::{AcceptancePolicy, ProgramStep, WeightProgram};

const MAX_PROGRAM_STEPS: usize = 4096;
const MAX_PROGRAM_WORK: u128 = 100_000_000;

pub(super) fn check(net: &Net, program: &WeightProgram, policy: &AcceptancePolicy) -> Result<()> {
    let steps = program.steps().len();
    if steps > MAX_PROGRAM_STEPS {
        return Err(Error::Wire(format!(
            "权重程序步骤数 {steps} 超过上限 {MAX_PROGRAM_STEPS}"
        )));
    }
    let params = net.trit_count() as u128;
    let width = net.input_dim() as u128;
    let output = net.output_dim() as u128;
    let net_work = params.saturating_add(width).saturating_add(output);
    let eval_work = net_work.saturating_mul(4);
    let mut work = net_work.saturating_mul(2);
    if let Some(probe) = &policy.probe {
        work = work.saturating_add((probe.len() as u128).saturating_mul(eval_work));
    }
    for step in program.steps() {
        let step_work = match step {
            ProgramStep::Gauge(rule) => gauge_work(rule, net, net_work),
            ProgramStep::ReadoutEdit(_) => 1,
            ProgramStep::LowRankGate(gate) => (gate.rows.len() as u128)
                .saturating_add(gate.cols.len() as u128)
                .saturating_add((gate.rows.len() as u128).saturating_mul(gate.cols.len() as u128))
                .saturating_add(1),
        };
        work = work.saturating_add(step_work).saturating_add(1);
        if work > MAX_PROGRAM_WORK {
            return Err(Error::Wire(format!(
                "权重程序累计估算工作量 {work} 超过上限 {MAX_PROGRAM_WORK}（步骤数 {steps}，参数量 {params}）"
            )));
        }
    }
    Ok(())
}

fn gauge_work(rule: &GaugeRule, net: &Net, net_work: u128) -> u128 {
    let mut work = 0_u128;
    let mut stack = vec![rule];
    while let Some(node) = stack.pop() {
        let one = match node {
            GaugeRule::Nop | GaugeRule::SetScale { .. } => 1,
            GaugeRule::SwapAdjacent { layer } | GaugeRule::SwapAdjacentRow { layer, .. } => {
                next_rows(net, *layer).saturating_mul(2).saturating_add(1)
            }
            GaugeRule::NegateRow { layer, .. } => next_rows(net, *layer).saturating_add(1),
            GaugeRule::Seq { first, second } => {
                stack.push(second);
                stack.push(first);
                net_work.saturating_add(2)
            }
        };
        work = work.saturating_add(one);
        if work > MAX_PROGRAM_WORK {
            return work;
        }
    }
    work
}

fn next_rows(net: &Net, layer: usize) -> u128 {
    layer
        .checked_add(1)
        .and_then(|index| net.layers().get(index))
        .map_or(1, |next| next.rows() as u128)
}
