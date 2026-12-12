//! 一次赋值搜索的结论：证伪、判完、判不完——判不完还要说清是哪一种。

use crate::prove::witness::Witness;
use trit_mdd::VAR_COUNT;

pub(in crate::prove) enum Outcome {
    /// 找到反例：代进去就不等，整数上的硬结论。
    Refuted(Witness),
    /// 网格把每个分歧点都覆盖到了，而且每点都算得出来——这是恒等，不是抽样。
    Proved {
        points: usize,
        degs: [u32; VAR_COUNT],
    },
    /// 网格点数够，但有 `failed` 点求值溢出或除不尽，那些点上的相等不能采信。
    Incomplete { points: usize, failed: usize },
    /// 次数或点数超出预算，只跑了抽样网格。
    Sampled,
}
