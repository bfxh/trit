//! 特征字典：6 个二次单项式与 4 个三次单项式及其标签/取值。

pub(crate) const CYCLE_PAIRS: [(usize, usize); 4] = [(0, 1), (1, 2), (2, 3), (3, 0)];
/// 6 个二次单项式 `c_i c_j`（i<j）。
pub(crate) const PAIR_TERMS: [(usize, usize); 6] =
    [(0, 1), (0, 2), (0, 3), (1, 2), (1, 3), (2, 3)];
/// 4 个三次单项式 `c_i c_j c_k`（i<j<k）；索引 0 即 E4.13 的 `c0c1c2`。
pub(crate) const TRIPLE_TERMS: [(usize, usize, usize); 4] =
    [(0, 1, 2), (0, 1, 3), (0, 2, 3), (1, 2, 3)];
pub(crate) const PAIR_TAGS: [&str; 6] = ["p01", "p02", "p03", "p12", "p13", "p23"];
pub(crate) const TRIPLE_TAGS: [&str; 4] = ["tri012", "tri013", "tri023", "tri123"];

pub(crate) fn term_value(c: &[f32], term: usize) -> f32 {
    if term < PAIR_TERMS.len() {
        let (i, j) = PAIR_TERMS[term];
        c[i] * c[j]
    } else {
        let (i, j, k) = TRIPLE_TERMS[term - PAIR_TERMS.len()];
        c[i] * c[j] * c[k]
    }
}
