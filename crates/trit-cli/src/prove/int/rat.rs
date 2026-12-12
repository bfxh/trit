//! `PExpr` → 有理式（分子/分母），以及整数后端的交叉相乘。
//!
//! 除法不留在树里：`a/b` 直接摊成分母 `b`、分子 `a`，最后两侧交叉相乘
//! `lhs.num * rhs.den ≡ rhs.num * lhs.den`。多项式环是整环，所以只要两个分母
//! 都不是零多项式，这就是「作为有理函数相等」的充要条件——注意它不保证两侧
//! 在使分母为零的点上有定义，那是求值层面的事，不是恒等式层面的事。

use trit_mdd::IntExpr;

use super::super::PExpr;

/// 分子/分母都写成多项式表达式。
pub(crate) struct Rat {
    pub num: IntExpr,
    pub den: IntExpr,
}

/// 把表达式摊成有理式；纯多项式会得到 `den = 1`。
pub(crate) fn to_rat(expr: &PExpr) -> Rat {
    match expr {
        PExpr::Const(value) => Rat::poly(IntExpr::constant(i128::from(*value))),
        PExpr::Var(var) => Rat::poly(IntExpr::Var(*var)),
        PExpr::Neg(inner) => {
            let r = to_rat(inner);
            Rat {
                num: IntExpr::Neg(Box::new(r.num)),
                den: r.den,
            }
        }
        PExpr::Add(a, b) => {
            let (x, y) = (to_rat(a), to_rat(b));
            Rat {
                num: add(mul(x.num, y.den.clone()), mul(y.num, x.den.clone())),
                den: mul(x.den, y.den),
            }
        }
        PExpr::Sub(a, b) => {
            let (x, y) = (to_rat(a), to_rat(b));
            Rat {
                num: sub(mul(x.num, y.den.clone()), mul(y.num, x.den.clone())),
                den: mul(x.den, y.den),
            }
        }
        PExpr::Mul(a, b) => {
            let (x, y) = (to_rat(a), to_rat(b));
            Rat {
                num: mul(x.num, y.num),
                den: mul(x.den, y.den),
            }
        }
        PExpr::Div(a, b) => {
            let (x, y) = (to_rat(a), to_rat(b));
            Rat {
                num: mul(x.num, y.den),
                den: mul(x.den, y.num),
            }
        }
        PExpr::Pow(base, exp) => {
            let r = to_rat(base);
            let exp = *exp as usize;
            Rat {
                num: IntExpr::pow(r.num, exp),
                den: if is_one(&r.den) {
                    r.den
                } else {
                    IntExpr::pow(r.den, exp)
                },
            }
        }
    }
}

impl Rat {
    fn poly(expr: IntExpr) -> Self {
        Self {
            num: expr,
            den: IntExpr::constant(1),
        }
    }
}

pub(crate) fn is_one(expr: &IntExpr) -> bool {
    matches!(expr, IntExpr::Const(1))
}

fn is_zero(expr: &IntExpr) -> bool {
    matches!(expr, IntExpr::Const(0))
}

/// 乘法，顺手把乘 1 消掉：纯多项式路径因此与加除法之前完全同构。
pub(crate) fn mul(lhs: IntExpr, rhs: IntExpr) -> IntExpr {
    if is_one(&lhs) {
        rhs
    } else if is_one(&rhs) {
        lhs
    } else {
        IntExpr::times(lhs, rhs)
    }
}

fn add(lhs: IntExpr, rhs: IntExpr) -> IntExpr {
    if is_zero(&lhs) {
        rhs
    } else if is_zero(&rhs) {
        lhs
    } else {
        IntExpr::plus(lhs, rhs)
    }
}

fn sub(lhs: IntExpr, rhs: IntExpr) -> IntExpr {
    if is_zero(&rhs) {
        lhs
    } else if is_zero(&lhs) {
        IntExpr::Neg(Box::new(rhs))
    } else {
        IntExpr::minus(lhs, rhs)
    }
}
