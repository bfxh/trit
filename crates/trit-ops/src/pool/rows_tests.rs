//! `par_rows_mut` 的分片用例：拆出来给 compile_fail 文档腾行数预算。

use super::*;

#[test]
fn visits_every_row_when_len_is_not_divisible() {
    let mut hits = vec![0u32; 1003];
    // SAFETY: 每行只被一个 worker 拿一次，`+= 1` 不跨界。
    unsafe { par_rows_mut(hits.as_mut_ptr(), hits.len(), |p, _| *p += 1) };
    assert!(hits.iter().all(|&h| h == 1), "有行没被访问：分片漏了尾巴");
}
