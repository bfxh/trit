//! 端到端验收：证成、证伪、度上界缺口、删模数变红，以及 MDD 与穷举的交叉验证。
//!
//! 这里的用例刻意成对出现：**同一个形状的真等式与假等式**必须得到相反的结论，
//! 否则说明引擎在猜而不是在算。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::{Assignment, equivalent, eval};

use trit_mdd::cert::{CertError, verify_equiv, verify_identity};
use trit_mdd::residue::ModulusPlan;
use trit_mdd::{
    Config, Decision, Poly, PolyExpr, Verdict, decide_equiv, prove_equiv, prove_poly_identity,
};

fn var(name: &str) -> Expr {
    Expr::Var(name.to_string())
}

fn assignment(pairs: &[(&str, Ternary)]) -> Assignment {
    let mut out = Assignment::new();
    for (name, value) in pairs {
        out.set(*name, *value);
    }
    out
}

#[test]
fn de_morgan_is_proven_with_a_recheckable_table_certificate() {
    // ¬(a ∧ b) 与 ¬a ∨ ¬b 在 Kleene 语义下逐点相同。
    let lhs = Expr::logical_not(Expr::and(var("a"), var("b")));
    let rhs = Expr::or(Expr::logical_not(var("a")), Expr::logical_not(var("b")));
    let cfg = Config::default();
    let verdict = prove_equiv(&lhs, &rhs, Algebra::Kleene, &cfg);
    assert!(
        matches!(
            &verdict,
            Verdict::Proven(trit_mdd::Certificate::Table(cert)) if cert.points == 9
        ),
        "期望 9 点穷举表证书，实际 {verdict:?}"
    );
    verify_equiv(&verdict, &lhs, &rhs, Algebra::Kleene, cfg.max_verify_points)
        .expect("证书必须能被独立复算");

    // 证书不能自证：换掉命题就不认。
    let other = Expr::or(var("a"), var("b"));
    assert_eq!(
        verify_equiv(
            &verdict,
            &other,
            &rhs,
            Algebra::Kleene,
            cfg.max_verify_points
        ),
        Err(CertError::StatementMismatch)
    );
}

#[test]
fn wrong_rule_gets_a_counterexample_that_really_evaluates_differently() {
    // a ∧ (b ∨ c) 与 (a ∧ b) ∨ c 不等：a=0, b=0, c=X 时左边 0、右边 X。
    let lhs = Expr::and(var("a"), Expr::or(var("b"), var("c")));
    let rhs = Expr::or(Expr::and(var("a"), var("b")), var("c"));
    let cfg = Config::default();
    let verdict = prove_equiv(&lhs, &rhs, Algebra::Kleene, &cfg);
    let Verdict::Refuted(trit_mdd::Refutation::Assignment(witness)) = &verdict else {
        panic!("期望赋值反例，实际 {verdict:?}");
    };
    assert_ne!(witness.lhs, witness.rhs, "反例两侧必须真的不同");
    let replay = assignment(
        &witness
            .vars
            .iter()
            .zip(&witness.values)
            .map(|(name, value)| (name.as_str(), *value))
            .collect::<Vec<_>>(),
    );
    assert_ne!(
        eval(&lhs, &replay, Algebra::Kleene),
        eval(&rhs, &replay, Algebra::Kleene)
    );
    verify_equiv(&verdict, &lhs, &rhs, Algebra::Kleene, cfg.max_verify_points)
        .expect("反例必须能被独立复核");

    // 伪造一个「两侧相同」的反例，检查器必须拒绝。
    let mut forged = witness.clone();
    forged.lhs = forged.rhs;
    assert!(matches!(
        verify_equiv(
            &Verdict::Refuted(trit_mdd::Refutation::Assignment(forged)),
            &lhs,
            &rhs,
            Algebra::Kleene,
            cfg.max_verify_points
        ),
        Err(CertError::WitnessNotRefuting(_) | CertError::WitnessValueMismatch { .. })
    ));
}

#[test]
fn identity_is_proven_without_expanding_the_polynomial() {
    // (x + 1)^3 = x^3 + 3x^2 + 3x + 1 = x^3 + 1（mod 3），两侧结构不同。
    let lhs = PolyExpr::pow(PolyExpr::plus(PolyExpr::X, PolyExpr::constant(1)), 3);
    let rhs = PolyExpr::plus(PolyExpr::pow(PolyExpr::X, 3), PolyExpr::constant(1));
    assert_ne!(lhs, rhs, "用例必须是结构不同、语义相同的两侧");
    let plan = ModulusPlan::default_plan(4).expect("方案可构造");
    let verdict = prove_poly_identity(&lhs, &rhs, &plan);
    assert!(
        matches!(&verdict, Verdict::Proven(trit_mdd::Certificate::Residue(_))),
        "期望残数证书，实际 {verdict:?}"
    );
    verify_identity(&verdict, &lhs, &rhs).expect("残数证书必须能被复算");

    // 换命题不认。
    assert_eq!(
        verify_identity(&verdict, &rhs, &lhs),
        Err(CertError::StatementMismatch)
    );
}

#[test]
fn modulus_product_is_invisible_without_the_degree_bound() {
    // 取方案自己的模数乘积 P = ∏fᵢ：它对每个 fᵢ 取余都是 0，所以
    // 「P ≡ 0」在所有模数下都成立——这是残数法唯一会骗人的地方。
    let short = ModulusPlan::default_plan(9).expect("方案可构造");
    assert_eq!(short.total_degree(), 9);
    let product = short
        .moduli()
        .iter()
        .fold(Poly::one(), |acc, modulus| acc.mul(modulus));
    assert_eq!(product.degree(), Some(9));
    let lhs = PolyExpr::Leaf(product.clone());
    let rhs = PolyExpr::Leaf(Poly::zero());
    assert!(
        short
            .eval_residues(&lhs)
            .expect("逐模求值")
            .iter()
            .all(Poly::is_zero),
        "乘积对每个模数都必须取余为零"
    );

    // 总次数 9 < 10：余式全等，但推不出恒等，必须报 Unknown。
    let blind = prove_poly_identity(&lhs, &rhs, &short);
    assert!(
        matches!(
            blind,
            Verdict::Unknown(trit_mdd::UnknownReason::DegreeBound { .. })
        ),
        "总次数不足时必须报 Unknown，实际 {blind:?}"
    );

    // 总次数提到 14：多出来的 5 次模数不受乘积整除，差异立刻暴露。
    let full = ModulusPlan::default_plan(14).expect("方案可构造");
    assert!(full.total_degree() > 9);
    let caught = prove_poly_identity(&lhs, &rhs, &full);
    assert!(caught.is_refuted(), "总次数足够时必须抓住，实际 {caught:?}");
    verify_identity(&caught, &lhs, &rhs).expect("余式反例必须能被复算");

    // 从 14 次的方案里删掉一个模数（14 → 9），必须变红回 Unknown。
    let trimmed = ModulusPlan::new(full.moduli()[..full.moduli().len() - 1].to_vec())
        .expect("去掉一个模数后仍互素");
    assert_eq!(trimmed.total_degree(), 9);
    let again = prove_poly_identity(&lhs, &rhs, &trimmed);
    assert!(
        matches!(
            again,
            Verdict::Unknown(trit_mdd::UnknownReason::DegreeBound { .. })
        ),
        "删掉模数后必须变红（Unknown），实际 {again:?}"
    );

    // 同一方案下把右侧改成同一个乘积，必须证成——证明变红是差异造成的，不是方案坏了。
    let same = prove_poly_identity(&lhs, &PolyExpr::Leaf(product), &trimmed);
    assert!(same.is_proven(), "同一表达式必须证成，实际 {same:?}");
}

#[test]
fn tampered_residue_certificate_is_rejected() {
    // (x^2 + 1)(x^2 − 1) = x^4 − 1 是真恒等，次数上界 5，方案总次数正好 5。
    let lhs = PolyExpr::times(
        PolyExpr::plus(PolyExpr::pow(PolyExpr::X, 2), PolyExpr::constant(1)),
        PolyExpr::plus(PolyExpr::pow(PolyExpr::X, 2), PolyExpr::constant(-1)),
    );
    let rhs = PolyExpr::plus(PolyExpr::pow(PolyExpr::X, 4), PolyExpr::constant(-1));
    let plan = ModulusPlan::default_plan(5).expect("方案可构造");
    assert_eq!(plan.total_degree(), 5);
    let verdict = prove_poly_identity(&lhs, &rhs, &plan);
    let Verdict::Proven(trit_mdd::Certificate::Residue(cert)) = verdict.clone() else {
        panic!("期望残数证书，实际 {verdict:?}");
    };
    verify_identity(&verdict, &lhs, &rhs).expect("原证书可复算");

    // 抽掉一个模数：证书自带的次数上界不再成立，检查器必须拒绝。
    let mut weak = cert.clone();
    weak.moduli.remove(0);
    weak.lhs_res.remove(0);
    weak.rhs_res.remove(0);
    assert!(matches!(
        verify_identity(
            &Verdict::Proven(trit_mdd::Certificate::Residue(weak)),
            &lhs,
            &rhs
        ),
        Err(CertError::DegreeBound { .. }) | Err(CertError::ResidueTableMismatch)
    ));
}

#[test]
fn mdd_agrees_with_exhaustive_truth_tables() {
    // 固定种子的伪随机公式：MDD 判定必须与 trit_eval 的穷举逐条一致，
    // 反例必须能被 trit_eval 复现。
    let names = ["a", "b", "c", "d"];
    let group_sizes = [1usize, 2, 3];
    let mut seed = 0x5eed_1234_abcd_0001u64;
    for round in 0..300 {
        let lhs = random_formula(&mut seed, &names, 3);
        let rhs = random_formula(&mut seed, &names, 3);
        let expected = equivalent(&lhs, &rhs, Algebra::Kleene)
            .expect("小公式在预算内")
            .equivalent;
        for group in group_sizes {
            let cfg = Config {
                group,
                max_verify_points: 100_000,
                ..Config::default()
            };
            let decision = decide_equiv(&lhs, &rhs, Algebra::Kleene, &cfg).expect("预算内");
            match (&decision, expected) {
                (Decision::Equivalent { .. }, true) => {}
                (Decision::Differ { vars, values, .. }, false) => {
                    let mut replay = Assignment::new();
                    for (name, value) in vars.iter().zip(values) {
                        replay.set(name.clone(), *value);
                    }
                    assert_ne!(
                        eval(&lhs, &replay, Algebra::Kleene),
                        eval(&rhs, &replay, Algebra::Kleene),
                        "第 {round} 轮 group={group}：MDD 反例复现失败"
                    );
                }
                (_, _) => {
                    panic!(
                        "第 {round} 轮 group={group}：MDD 与穷举不一致：{decision:?} vs {expected}"
                    )
                }
            }
        }
    }
}

#[test]
fn packed_levels_keep_the_same_semantics() {
    // 打包只该改深度，不该改判定。
    let lhs = Expr::and(
        Expr::or(var("a"), var("b")),
        Expr::logical_not(Expr::and(var("c"), var("d"))),
    );
    let rhs = Expr::and(
        Expr::or(var("a"), var("b")),
        Expr::or(Expr::logical_not(var("c")), Expr::logical_not(var("d"))),
    );
    for group in [1usize, 2, 4] {
        let cfg = Config {
            group,
            ..Config::default()
        };
        let verdict = prove_equiv(&lhs, &rhs, Algebra::Kleene, &cfg);
        assert!(
            verdict.is_proven(),
            "group={group} 应证成，实际 {verdict:?}"
        );
        verify_equiv(&verdict, &lhs, &rhs, Algebra::Kleene, cfg.max_verify_points)
            .expect("证书可复算");
    }
}

fn random_formula(seed: &mut u64, names: &[&str; 4], depth: usize) -> Expr {
    let pick = (next(seed) as usize) % (names.len() + 2);
    if depth == 0 || pick < 2 {
        return match pick {
            0 => Expr::Const(Ternary::False),
            1 => Expr::Const(Ternary::Unknown),
            _ => var(names[pick - 2]),
        };
    }
    let op = (next(seed) as usize) % 6;
    let left = random_formula(seed, names, depth - 1);
    let right = random_formula(seed, names, depth - 1);
    match op {
        0 => Expr::logical_not(left),
        1 => Expr::and(left, right),
        2 => Expr::or(left, right),
        3 => Expr::xor(left, right),
        4 => Expr::implies(left, right),
        _ => Expr::equiv(left, right),
    }
}

fn next(seed: &mut u64) -> u64 {
    *seed = seed
        .wrapping_mul(6_364_136_223_846_793_005)
        .wrapping_add(1_442_695_040_888_963_407);
    *seed >> 33
}
