//! CLI `task-combine` 的 tasks/λ 数量与 λ 有限性前置校验（控制行数）。

use crate::Error;

pub(super) fn check(tasks: usize, lambdas: &[f32]) -> Result<(), String> {
    if tasks != lambdas.len() {
        return Err(format!(
            "lambdas 数量 {} 与 tasks 数量 {tasks} 不一致",
            lambdas.len()
        ));
    }
    if let Some(&lambda) = lambdas.iter().find(|lambda| !lambda.is_finite()) {
        return Err(Error::InvalidLambda { lambda }.to_string());
    }
    Ok(())
}
