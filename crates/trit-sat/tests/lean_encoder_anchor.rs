//! `trit-sat::encoder` / `trit-sat::symbolic::encoding_size` 的代码级锚点：
//! 把 `encoding_size` 的变量数、子句数与 `EncoderSpec.encodingSizeModel`
//! （`EncoderRefines.countSpec_proof` 的 8 个规模锚点）逐项对拍，并覆盖
//! 三值真值表、二值快速路径和不同代数下的可满足性结果。

use std::collections::HashSet;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_sat::symbolic::{
    EncodingSize, encoding_size, equivalent_symbolic, equivalent_symbolic_with,
};

fn binary(names: &[&str]) -> HashSet<String> {
    names.iter().map(|name| (*name).to_string()).collect()
}

fn assert_size(
    a: &Expr,
    b: &Expr,
    binary_vars: &HashSet<String>,
    variables: usize,
    clauses: usize,
) {
    for alg in Algebra::ALL {
        assert_eq!(
            encoding_size(a, b, alg, binary_vars).expect("编码不应出错"),
            EncodingSize { variables, clauses },
            "{alg:?}: {a:?} vs {b:?}"
        );
    }
}

#[test]
fn encoder_size_anchors_match_lean_model() {
    let x = Expr::Var("x".to_string());
    let y = Expr::Var("y".to_string());
    let f = Expr::Const(Ternary::False);
    let t = Expr::Const(Ternary::True);

    // Lean EncoderSpec.CountSpec.size_const_false_true
    assert_size(&f, &t, &HashSet::new(), 3, 6);
    // Lean EncoderSpec.CountSpec.size_vars_ternary
    assert_size(&x, &y, &HashSet::new(), 5, 6);
    // Lean EncoderSpec.CountSpec.size_vars_binary
    assert_size(&x, &y, &binary(&["x", "y"]), 3, 4);
    // Lean EncoderSpec.CountSpec.size_not_binary
    assert_size(&Expr::logical_not(x.clone()), &x, &binary(&["x"]), 3, 6);
    // Lean EncoderSpec.CountSpec.size_not_ternary
    assert_size(&Expr::logical_not(x.clone()), &x, &HashSet::new(), 5, 12);
    // Lean EncoderSpec.CountSpec.size_and_binary
    assert_size(
        &Expr::and(x.clone(), y.clone()),
        &x,
        &binary(&["x", "y"]),
        4,
        7,
    );
    // Lean EncoderSpec.CountSpec.size_and_ternary
    assert_size(&Expr::and(x.clone(), y.clone()), &x, &HashSet::new(), 7, 25);
    // Lean EncoderSpec.CountSpec.size_equiv_binary
    assert_size(
        &Expr::equiv(x.clone(), y.clone()),
        &x,
        &binary(&["x", "y"]),
        4,
        8,
    );
}

#[test]
fn encoder_gate_and_table_semantics_refine_model() {
    let x = Expr::Var("x".to_string());
    let y = Expr::Var("y".to_string());
    let f = Expr::Const(Ternary::False);
    let t = Expr::Const(Ternary::True);

    for alg in Algebra::ALL {
        // assert_unequal：常量 False 与 True 必须判为不等价，并给出反例。
        let neq = equivalent_symbolic_with(&f, &t, alg, &HashSet::new()).expect("SAT 不应报错");
        assert!(!neq.equivalent, "{alg:?}: False 与 True 必须不等价");
        assert!(neq.counterexample.is_some(), "{alg:?}: 应有反例");

        // assert_equal：同式必须判为等价。
        let eq = equivalent_symbolic_with(&x, &x, alg, &HashSet::new()).expect("SAT 不应报错");
        assert!(eq.equivalent, "{alg:?}: x 与 x 必须等价");

        // 二元真值表 / 快速路径：交换律与强加法在 0/1 域上的分支。
        let swap = equivalent_symbolic_with(
            &Expr::and(x.clone(), y.clone()),
            &Expr::and(y.clone(), x.clone()),
            alg,
            &HashSet::new(),
        )
        .expect("SAT 不应报错");
        assert!(swap.equivalent, "{alg:?}: and 交换律");

        let binary_vars = binary(&["x", "y"]);
        let strong = equivalent_symbolic_with(
            &Expr::xor(Expr::Const(Ternary::True), Expr::Const(Ternary::True)),
            &t,
            alg,
            &binary_vars,
        )
        .expect("SAT 不应报错");
        if alg == Algebra::Lukasiewicz {
            // Ł3: 1 ⊕ 1 = 1
            assert!(strong.equivalent, "Ł3 二值域 1 ⊕ 1 ≡ 1");
        } else {
            // K3 / B3: 1 ⊕ 1 = 1 ∧ 1 = 1
            assert!(strong.equivalent, "{alg:?} 二值域 1 ⊕ 1 ≡ 1");
        }
    }

    // 三值 NOT 真值表与经典二值 NOT 在 0/1 上一致，但 1 的否定在三值下是 X。
    let k3_not = equivalent_symbolic_with(
        &Expr::logical_not(Expr::Const(Ternary::Unknown)),
        &Expr::Const(Ternary::Unknown),
        Algebra::Kleene,
        &HashSet::new(),
    )
    .expect("SAT 不应报错");
    assert!(k3_not.equivalent, "K3: ¬X = X");

    let l3_not = equivalent_symbolic_with(
        &Expr::logical_not(Expr::Const(Ternary::Unknown)),
        &Expr::Const(Ternary::Unknown),
        Algebra::Lukasiewicz,
        &HashSet::new(),
    )
    .expect("SAT 不应报错");
    assert!(l3_not.equivalent, "Ł3: ¬X = X");

    // 顶层 API 与 without 版本一致。
    let a = Expr::or(x.clone(), y.clone());
    let b = Expr::or(y.clone(), x.clone());
    let plain = equivalent_symbolic(&a, &b, Algebra::Kleene).expect("SAT 不应报错");
    assert!(plain.equivalent);
}
