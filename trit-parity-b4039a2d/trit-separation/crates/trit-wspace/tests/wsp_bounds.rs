//! WSP1 `arch` 维度回归：超大列数必须在 `Vec` 分配之前返回 Err。

use trit_wspace::codec::from_wsp;

#[test]
fn huge_arch_is_rejected_before_allocation() {
    let text = "wsp1\narch 10000000000000 100\n";
    let err = from_wsp(text).expect_err("1e13 列必须被拒");
    assert!(err.to_string().contains("超过"), "{err}");
}
