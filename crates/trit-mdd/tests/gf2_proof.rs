//! `GF(2^k)` 层的验收：域算术、CRT、以及「真等式证成 / 假等式出反例」成对出现。

use trit_mdd::gf2::{Gf2, Gf2Error, Plan2, Poly2};
use trit_mdd::{
    Cert2Error, Poly2Expr, Unknown2, Verdict2, prove_poly2_identity, verify_residue_cert2,
};

fn plus(a: Poly2Expr, b: Poly2Expr) -> Poly2Expr {
    a.plus(b)
}

fn times(a: Poly2Expr, b: Poly2Expr) -> Poly2Expr {
    a.times(b)
}

fn constant(value: u8) -> Poly2Expr {
    Poly2Expr::Const(value)
}

#[test]
fn aes_field_multiplication_matches_known_vectors() {
    let field = Gf2::new(8).expect("k=8 有默认约简多项式");
    // AES 标准测试向量。
    assert_eq!(field.mul(0x57, 0x83), 0xC1);
    assert_eq!(field.mul(0x53, 0xCA), 0x01);
    assert_eq!(field.mul(0x02, 0x80), 0x1B);
    assert_eq!(field.mul(0x00, 0xFF), 0x00);
    assert_eq!(field.mul(0x01, 0xA5), 0xA5);
    // 每个非零元素都有逆。
    for value in 1u8..=255 {
        let inverse = field.inv(value).expect("非零元素可逆");
        assert_eq!(field.mul(value, inverse), 1, "0x{value:02x} 的逆不对");
    }
}

#[test]
fn default_moduli_are_irreducible_for_every_width() {
    for width in 1..=8u8 {
        let field = Gf2::new(width).expect("标准表可用");
        assert_eq!(field.width(), width);
        assert_eq!(field.points(), 1usize << width);
    }
    // 指定可约模必须当场拒绝：x^4 + x^2 + 1 = (x^2 + x + 1)^2。
    let rejected = Gf2::with_modulus(4, 0b10101);
    assert_eq!(rejected, Err(Gf2Error::NotIrreducible(0b10101)));
}

#[test]
fn plan_rejects_non_coprime_moduli() {
    let field = Gf2::new(4).expect("k=4");
    let a = Poly2::from_coeffs(field, &[0, 1]).expect("x");
    let b = Poly2::from_coeffs(field, &[0, 0, 1]).expect("x^2");
    assert_eq!(
        Plan2::new(field, vec![a, b]),
        Err(Gf2Error::NotCoprime),
        "x 与 x^2 有公因子，不能同进一个 CRT 方案"
    );
}

#[test]
fn crt_round_trips_on_pseudo_random_polynomials() {
    let field = Gf2::new(8).expect("k=8");
    let plan = Plan2::linear(field, 8).expect("8 个线性模数");
    assert_eq!(plan.total_degree(), 8);

    let mut state = 0x1234_5678u32;
    for _ in 0..64 {
        let mut coeffs = Vec::new();
        for _ in 0..=6 {
            state = state.wrapping_mul(1_664_525).wrapping_add(1_013_904_223);
            coeffs.push(((state >> 16) as u8) & field.mask());
        }
        let poly = Poly2::from_coeffs(field, &coeffs).expect("系数合法");
        let residues = plan.residues(&poly).expect("逐模取余");
        let rebuilt = plan.crt_reconstruct(&residues).expect("CRT 重建");
        assert_eq!(rebuilt, poly, "次数 < 总次数时必须原样还原");
    }
}

#[test]
fn field_identity_is_proven_with_recheckable_certificate() {
    let field = Gf2::new(8).expect("k=8");
    let a = 0x57u8;
    let b = 0x83u8;
    // (x + a)(x + b) = x^2 + (a+b)x + ab，加法是 XOR，乘法是域乘。
    let lhs = times(
        plus(Poly2Expr::X, constant(a)),
        plus(Poly2Expr::X, constant(b)),
    );
    let rhs = plus(
        plus(
            Poly2Expr::X.pow(2),
            times(constant(field.add(a, b)), Poly2Expr::X),
        ),
        constant(field.mul(a, b)),
    );
    let plan = Plan2::linear(field, 3).expect("3 个线性模数");

    let verdict = prove_poly2_identity(field, &lhs, &rhs, &plan).expect("判定");
    let certificate = match verdict {
        Verdict2::Proven { certificate, .. } => certificate,
        other => panic!("应当证成，实际 {other:?}"),
    };
    verify_residue_cert2(&certificate, field, &lhs, &rhs).expect("证书可复核");
}

#[test]
fn carry_arithmetic_gets_a_counterexample() {
    let field = Gf2::new(8).expect("k=8");
    let a = 0x57u8;
    let b = 0x83u8;
    let lhs = times(
        plus(Poly2Expr::X, constant(a)),
        plus(Poly2Expr::X, constant(b)),
    );
    // 把 XOR 写成普通加法：0x57 + 0x83 = 0xDA，而 0x57 ^ 0x83 = 0xD4。
    let wrong_sum = a.wrapping_add(b);
    assert_ne!(wrong_sum, field.add(a, b), "构造反例前提：进位确实发生");
    let rhs = plus(
        plus(
            Poly2Expr::X.pow(2),
            times(constant(wrong_sum), Poly2Expr::X),
        ),
        constant(field.mul(a, b)),
    );
    let plan = Plan2::linear(field, 3).expect("3 个线性模数");

    let verdict = prove_poly2_identity(field, &lhs, &rhs, &plan).expect("判定");
    let (index, lhs_res, rhs_res) = match verdict {
        Verdict2::Refuted {
            index, lhs, rhs, ..
        } => (index, lhs, rhs),
        other => panic!("应当出反例，实际 {other:?}"),
    };
    assert!(index < 3);
    assert_ne!(lhs_res, rhs_res, "反例模数下两侧余式必须真的不等");
}

#[test]
fn frobenius_identity_needs_no_expansion() {
    let field = Gf2::new(8).expect("k=8");
    // 特征 2： (x+1)^(2^7) = x^(2^7) + 1。
    let lhs = plus(Poly2Expr::X, constant(1)).pow(128);
    let rhs = plus(Poly2Expr::X.pow(128), constant(1));
    assert_eq!(lhs.degree_bound(), 128);
    let plan = Plan2::linear(field, 129).expect("129 个线性模数");
    assert_eq!(plan.total_degree(), 129);

    let verdict = prove_poly2_identity(field, &lhs, &rhs, &plan).expect("判定");
    assert!(
        matches!(verdict, Verdict2::Proven { .. }),
        "Frobenius 恒等式应当证成，实际 {verdict:?}"
    );

    // 交叉验证：展开求值与逐模求值必须一致（小规模点上抽查）。
    let expanded = lhs.eval(field).expect("展开 (x+1)^128");
    let modulus = plan.moduli()[7].clone();
    assert_eq!(
        expanded.rem(&modulus).expect("取余"),
        lhs.eval_mod(field, &modulus).expect("投影"),
        "展开后取余与不展开投影必须同余"
    );
}

#[test]
fn insufficient_degree_reports_unknown() {
    let field = Gf2::new(8).expect("k=8");
    let lhs = plus(Poly2Expr::X, constant(1)).pow(8);
    let rhs = plus(Poly2Expr::X.pow(8), constant(1));
    let plan = Plan2::linear(field, 2).expect("2 个线性模数");
    let verdict = prove_poly2_identity(field, &lhs, &rhs, &plan).expect("判定");
    match verdict {
        Verdict2::Unknown(Unknown2::DegreeBound { need, have }) => {
            assert_eq!(need, 9);
            assert_eq!(have, 2);
        }
        other => panic!("次数不足必须报 Unknown，实际 {other:?}"),
    }
}

#[test]
fn tampered_certificate_is_rejected() {
    let field = Gf2::new(8).expect("k=8");
    let a = 0x57u8;
    let a2 = field.mul(a, a);
    let a3 = field.mul(a2, a);
    // 特征 2： (x+a)^3 = x^3 + a·x^2 + a^2·x + a^3（二项式系数 3 ≡ 1）。
    let lhs = plus(Poly2Expr::X, constant(a)).pow(3);
    let rhs = plus(
        plus(Poly2Expr::X.pow(3), times(constant(a), Poly2Expr::X.pow(2))),
        plus(times(constant(a2), Poly2Expr::X), constant(a3)),
    );
    let plan = Plan2::linear(field, 4).expect("4 个线性模数");
    let verdict = prove_poly2_identity(field, &lhs, &rhs, &plan).expect("判定");
    let mut certificate = match verdict {
        Verdict2::Proven { certificate, .. } => certificate,
        other => panic!("应当证成，实际 {other:?}"),
    };

    verify_residue_cert2(&certificate, field, &lhs, &rhs).expect("原证书可复核");
    certificate.lhs_res[0] = certificate.lhs_res[0]
        .add(&Poly2::one(field))
        .expect("加一");
    assert_eq!(
        verify_residue_cert2(&certificate, field, &lhs, &rhs),
        Err(Cert2Error::ResidueTableMismatch),
        "改过余式表的证书必须被拒"
    );
}
