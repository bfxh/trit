//! 扫描顺序的钉子：每条测试都按「改回旧实现必须变红」写。

mod deep;
use super::search;
use crate::prove::PExpr;
use trit_mdd::Var;

/// 八个变量都在场时，宽扫必须走到最后一个（`q`，下标 7）——旧实现只取前四个，漏的正是这里。
#[test]
fn wide_pass_reaches_the_last_variable() {
    let mut lhs = PExpr::Var(Var(0));
    for index in 1..8 {
        lhs = PExpr::Add(Box::new(lhs), Box::new(PExpr::Var(Var(index))));
    }
    let rhs = PExpr::Add(Box::new(lhs.clone()), Box::new(PExpr::Var(Var(7))));
    let found = search(&lhs, &rhs, false).expect("八个变量都在场，应当找到反例");
    assert_ne!(found.point[7], 0, "反例必须落在 q 上：{:?}", found.point);
}

/// 宽扫的值域只有 `{0, 1, -1}`，`x^3` 与 `x` 在这三个点上都相等；只有深扫多出来
/// 的 `2` / `-2` / `3` 才能把它们分开。断言这一点，深扫的值域就不能被削回宽扫。
#[test]
fn deep_pass_must_go_past_minus_one() {
    let lhs = PExpr::Pow(Box::new(PExpr::Var(Var(0))), 3);
    let rhs = PExpr::Var(Var(0));
    let found = search(&lhs, &rhs, false).expect("x^3 和 x 在 2 上不等，应当找到反例");
    assert!(
        found.point[0].abs() >= 2,
        "反例应落在 ±2 或 3：{:?}",
        found.point
    );
}
