//! 三值元胞自动机必须区分 Unknown 与 False，不能把第三态折成 0 查表。

use trit_core::value::Ternary;
use trit_machines::ca::{Rule, step};

#[test]
fn ca_step_keeps_unknown_distinct_from_false() {
    // sum=0 → False，sum=1 → True：中心格是 X 时邻域和必须取 1。
    let rule = Rule([
        Ternary::False,
        Ternary::True,
        Ternary::False,
        Ternary::False,
        Ternary::False,
        Ternary::False,
        Ternary::False,
    ]);
    assert_eq!(step(&rule, &[Ternary::False]), vec![Ternary::False]);
    assert_eq!(step(&rule, &[Ternary::Unknown]), vec![Ternary::True]);
}
