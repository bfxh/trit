//! `PExpr` 方法层（项数估计、除法搬分母）的测试。

use super::*;
use trit_mdd::Var;

#[test]
fn to_fraction_moves_division_to_the_denominator() {
    // `(x+1)/2` 的分母是 `1*2`，不化简；只要不是 1 就说明除法被搬到了分母上。
    let expr = PExpr::Div(
        Box::new(add(PExpr::Var(Var::X), one())),
        Box::new(PExpr::Const(2)),
    );
    let (num, den) = to_fraction(&expr);
    assert!(!is_one(&den), "分母不应被压成 1");
    assert!(!is_one(&num));
}

#[test]
fn terms_upper_estimates_expansion() {
    let base = PExpr::Add(Box::new(PExpr::Var(Var::X)), Box::new(PExpr::Const(1)));
    let expr = PExpr::Pow(Box::new(base), 1000);
    assert_eq!(expr.terms_upper(), 1001);
}

#[test]
fn terms_upper_adds_up_instead_of_repricing_by_total_degree() {
    // (x+y+z)^10 有 C(12,2)=66 项；再加一个常数项就是 67。按整体次数套
    // C(d+v,v) 会给 286——多出来的 219 项只是因为表达式不再齐次。
    let sum3 = PExpr::Add(
        Box::new(PExpr::Add(
            Box::new(PExpr::Var(Var::X)),
            Box::new(PExpr::Var(Var::Y)),
        )),
        Box::new(PExpr::Var(Var::Z)),
    );
    let pow = PExpr::Pow(Box::new(sum3), 10);
    assert_eq!(pow.terms_upper(), 66);
    let shifted = PExpr::Add(Box::new(pow), Box::new(PExpr::Const(1)));
    assert_eq!(shifted.terms_upper(), 67);
}
