//! 每个变量的次数上界类型。算上界的那一步在 `complete.rs`——它要给同式短路，得看两侧。

use trit_mdd::VAR_COUNT;

pub(super) type Degs = [u32; VAR_COUNT];

#[cfg(test)]
#[path = "ratio_tests.rs"]
mod tests;
