//! 从 `analyze` 候选构造训练样本（拆自 `learned.rs`）：先校验每条编辑在网络上合法。

use crate::analyze::Analysis;
use crate::edit::Patch;
use crate::error::Result;
use crate::net::Net;
use crate::oracle::Oracle;

use super::Sample;
use super::features::FeatureTable;

pub(super) fn from_analysis(
    net: &Net,
    oracle: &Oracle,
    analysis: &Analysis,
) -> Result<Vec<Sample>> {
    let table = FeatureTable::new(net, oracle, analysis.candidates.len(), "学习式样本")?;
    let mut samples = Vec::with_capacity(analysis.candidates.len());
    for impact in &analysis.candidates {
        Patch::new(vec![impact.edit.clone()]).validate(net)?;
        let total = analysis
            .before_loss
            .saturating_add(impact.after_loss)
            .max(1) as f32;
        samples.push(Sample {
            features: table.extract(&impact.edit),
            target: impact.gain as f32 / total,
        });
    }
    Ok(samples)
}
