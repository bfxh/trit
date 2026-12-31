//! `trit-sat::symbolic` 的代码级锚点：把 `equivalent_symbolic_with`、
//! `minimal_counterexample`、`satisfiable`、`premise_counterexample` 的行为
//! 对拍 `SymbolicSpec` / `SymbolicRefines` 的模型解码、假设文字、对偶最小化
//! 与追加约束契约。

use std::collections::HashSet;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::eval::eval;
use trit_sat::symbolic::{
    equivalent_symbolic_with, minimal_counterexample, premise_counterexample, satisfiable,
};

fn var(name: &str) -> Expr {
    Expr::Var(name.to_string())
}

#[test]
fn symbolic_result_shape_matches_lean_model() {
    let x = var("x");
    let y = var("y");
    for alg in Algebra::ALL {
        let equal = equivalent_symbolic_with(&x, &x, alg, &HashSet::new()).expect("SAT 不应报错");
        assert!(equal.equivalent, "{alg:?}: x 与 x 等价");
        assert!(equal.counterexample.is_none(), "{alg:?}: 等价时无反例");
        assert!(equal.counterexample_assignment.is_none());
        assert_eq!(equal.variable_count, 1);

        let different =
            equivalent_symbolic_with(&x, &y, alg, &HashSet::new()).expect("SAT 不应报错");
        assert!(!different.equivalent, "{alg:?}: x 与 y 不等价");
        let asg = different
            .counterexample_assignment
            .clone()
            .expect("SAT 时返回反例赋值");
        assert_ne!(
            eval(&x, &asg, alg),
            eval(&y, &asg, alg),
            "{alg:?}: 反例必须区分两边"
        );
        assert!(different.counterexample.is_some());
        assert_eq!(different.variable_count, 2);
    }
}

#[test]
fn symbolic_assumptions_and_minimal_counterexample_match_model() {
    // a & (b | !b) 与 0 在 b 二值、a 三值时，反例只需固定 a=1；b 应被删掉。
    let a = Expr::and(var("a"), Expr::or(var("b"), Expr::logical_not(var("b"))));
    let zero = Expr::Const(Ternary::False);
    let binary_b: HashSet<String> = ["b".to_string()].into_iter().collect();

    for alg in Algebra::ALL {
        let witness = minimal_counterexample(&a, &zero, alg, &binary_b)
            .expect("SAT 不应报错")
            .expect("应不等价");
        assert_eq!(witness.get("a"), Some(Ternary::True), "{alg:?}");
        assert_eq!(witness.get("b"), None, "{alg:?}: b 应被最小化掉");
        assert_eq!(witness.len(), 1, "{alg:?}");

        // 充分性：未固定变量 b 的每种二值补全都必须继续区分两边。
        for bit in [false, true] {
            let mut completed = witness.clone();
            completed.set("b", Ternary::from_bool(bit));
            assert_ne!(
                eval(&a, &completed, alg),
                eval(&zero, &completed, alg),
                "{alg:?}: b={bit} 的补全也必须区分"
            );
        }

        // 极小性：释放保留的 a 后，存在补全使两边相等（a=0, b=1 时两边均为 0）。
        let mut released = witness.clone();
        released.set("a", Ternary::False);
        released.set("b", Ternary::True);
        assert_eq!(
            eval(&a, &released, alg),
            eval(&zero, &released, alg),
            "{alg:?}: 删掉 a 后应能恢复两边相等"
        );

        // 等价时返回 None。
        assert!(
            minimal_counterexample(&a, &a, alg, &binary_b)
                .expect("SAT 不应报错")
                .is_none(),
            "{alg:?}: 等价时无反例"
        );
    }

    // 二值域下 a & b 与 a：两个变量都必须保留；各自释放后都能找到相等的补全。
    let conjunction = Expr::and(var("a"), var("b"));
    let plain = var("a");
    let binary_ab: HashSet<String> = ["a".to_string(), "b".to_string()].into_iter().collect();
    for alg in Algebra::ALL {
        let witness = minimal_counterexample(&conjunction, &plain, alg, &binary_ab)
            .expect("SAT 不应报错")
            .expect("应不等价");
        assert_eq!(witness.get("a"), Some(Ternary::True), "{alg:?}");
        assert_eq!(witness.get("b"), Some(Ternary::False), "{alg:?}");
        assert_eq!(witness.len(), 2, "{alg:?}");

        let mut drop_a = witness.clone();
        drop_a.set("a", Ternary::False);
        assert_eq!(
            eval(&conjunction, &drop_a, alg),
            eval(&plain, &drop_a, alg),
            "{alg:?}: 释放 a 后应可相等"
        );

        let mut drop_b = witness.clone();
        drop_b.set("b", Ternary::True);
        assert_eq!(
            eval(&conjunction, &drop_b, alg),
            eval(&plain, &drop_b, alg),
            "{alg:?}: 释放 b 后应可相等"
        );
    }
}

#[test]
fn symbolic_satisfiable_and_premise_match_lean_model() {
    let x = var("x");
    let y = var("y");
    for alg in Algebra::ALL {
        // satisfiable 的追加约束强制根节点为 True：False / Unknown 均无见证。
        assert!(
            satisfiable(&Expr::Const(Ternary::False), alg, &HashSet::new())
                .expect("SAT 不应报错")
                .is_none(),
            "{alg:?}: False 不可满足"
        );
        assert!(
            satisfiable(&Expr::Const(Ternary::Unknown), alg, &HashSet::new())
                .expect("SAT 不应报错")
                .is_none(),
            "{alg:?}: Unknown 不是 True"
        );
        let witness = satisfiable(&Expr::Const(Ternary::True), alg, &HashSet::new())
            .expect("SAT 不应报错")
            .expect("True 应可满足");
        assert!(witness.is_empty(), "{alg:?}: 常量无变量");

        let xw = satisfiable(&x, alg, &HashSet::new())
            .expect("SAT 不应报错")
            .expect("x 可满足为 True");
        assert_eq!(xw.get("x"), Some(Ternary::True), "{alg:?}");

        // premise_counterexample：前提确定为 True 且断言不为 True。
        assert!(
            premise_counterexample(&x, &x, alg, &HashSet::new())
                .expect("SAT 不应报错")
                .is_none(),
            "{alg:?}: x ⇒ x 无反例"
        );
        let premise = Expr::Const(Ternary::True);
        let assertion = Expr::Const(Ternary::False);
        let ce = premise_counterexample(&premise, &assertion, alg, &HashSet::new())
            .expect("SAT 不应报错")
            .expect("True ⇒ False 应有反例");
        assert_eq!(eval(&premise, &ce, alg), Ternary::True, "{alg:?}");
        assert_ne!(eval(&assertion, &ce, alg), Ternary::True, "{alg:?}");

        let conjunction = Expr::and(x.clone(), y.clone());
        let ce = premise_counterexample(&x, &conjunction, alg, &HashSet::new())
            .expect("SAT 不应报错")
            .expect("x ⇒ x&y 应有反例");
        assert_eq!(eval(&x, &ce, alg), Ternary::True, "{alg:?}");
        assert_ne!(eval(&conjunction, &ce, alg), Ternary::True, "{alg:?}");
        assert!(ce.get("x").is_some(), "{alg:?}: 前提变量应入赋值");
        assert!(ce.get("y").is_some(), "{alg:?}: 断言变量应入赋值");
    }
}
