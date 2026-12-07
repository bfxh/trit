//! 深扫开关的钉子：默认只到前四个，打开后必须覆盖到第五个。

use super::super::search;
use crate::prove::PExpr;
use trit_mdd::Var;

/// `u` 是第五个变量（下标 4），`u^3 - u` 只在 `±2` / `3` 上非零——默认深扫只看前四个，
/// 必然漏掉；打开 `--witness-deep` 后必须命中 `u = 2`。
#[test]
fn deep_mode_reaches_the_fifth_variable() {
    let mut lhs = PExpr::Var(Var(0));
    for index in 1..8 {
        lhs = PExpr::Add(Box::new(lhs), Box::new(PExpr::Var(Var(index))));
    }
    let bump = PExpr::Sub(
        Box::new(PExpr::Pow(Box::new(PExpr::Var(Var(4))), 3)),
        Box::new(PExpr::Var(Var(4))),
    );
    let rhs = PExpr::Add(Box::new(lhs.clone()), Box::new(bump));
    assert!(
        search(&lhs, &rhs, false).is_none(),
        "默认只到前四个，u 恒为 0，应当漏掉"
    );
    let found = search(&lhs, &rhs, true).expect("深扫覆盖全变量后应当找到 u=2");
    assert_eq!(found.point[4], 2);
}
