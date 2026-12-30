//! `prove` 的规模上限：残数预算、展开项数、完备网格点数。
use clap::Args;
#[derive(Debug, Args)]
pub(crate) struct LimitArgs {
    /// 残数预算：`GF(3)` 是模数总次数下限，`GF(2^k)` 是线性模数个数。
    #[arg(long, value_name = "N")]
    pub(crate) budget: Option<usize>,
    /// 展开项数的估计上限。超过就不展开：`--int` 判不了，自动流水线退回模 `n` 结论。
    #[arg(long = "max-terms", value_name = "N", default_value_t = 60_000)]
    pub(crate) max_terms: usize,
    /// 完备网格的点数预算；不给就用 `--witness-deep` 那一档。
    #[arg(long = "witness-points", value_name = "N", requires = "witness")]
    pub(crate) witness_points: Option<usize>,
}
