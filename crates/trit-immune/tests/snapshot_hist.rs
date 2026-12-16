//! 快照 NODE 的 hist_len 回归：超大声明必须在分配前被夹住并返回 Err。

#[test]
fn huge_hist_len_is_rejected_without_capacity_overflow() {
    let text = "trit-immune-snapshot v1\nCOVERED\t0\t0\t0000000000000000\n\
                NODE\t0\t-\tDELTA\tx\t0\t0\t18446744073709551615\n";
    let Err(err) = trit_immune::snapshot::parse(text) else {
        panic!("usize::MAX 条历史必须被拒");
    };
    assert!(err.contains("历史条目不足"), "{err}");
}
