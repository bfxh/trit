//! Lean 向量的隐藏候选探针：把私有候选生成接口暴露给 `examples/lean_vectors`。

use super::{PlanOptions, candidates, guard};
use crate::error::Result;
use crate::net::Net;
use crate::oracle::Oracle;
use crate::trit::Trit;
/// 隐藏候选探针返回项：`(layer, row, targets, score)`。
pub type HiddenCandidateProbe = (usize, usize, Vec<Trit>, usize);

/// 真跑隐藏候选生成，返回 `(layer, row, targets, score)`。
#[doc(hidden)]
pub fn lean_hidden_candidates(
    net: &Net,
    oracle: &Oracle,
    options: &PlanOptions,
    used_rows: &[(usize, usize)],
) -> Result<Vec<HiddenCandidateProbe>> {
    guard::check_sampling(net, oracle)?;
    let inputs = oracle.inputs();
    let acts = candidates::collect_activations(net, inputs)?;
    let mismatches = oracle.mismatches(net)?;
    let found = candidates::hidden_candidates(net, oracle, &acts, &mismatches, options, used_rows)?;
    Ok(found
        .into_iter()
        .map(|item| (item.layer, item.row, item.targets, item.score))
        .collect())
}
