//! 证书复核健全性回归：变量表覆盖、反例右值核对、次数上界饱和、GF(2^k) 越界常数。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_mdd::expr2::{
    Cert2Error, Poly2Expr, ResidueCert2, Unknown2, Verdict2, degree_bound as degree_bound2,
    prove_poly2_identity, verify_residue_cert2,
};
use trit_mdd::gf2::{Gf2, Gf2Error, Plan2, Poly2};
use trit_mdd::{
    AssignmentWitness, CertError, Certificate, ModulusPlan, Poly, PolyExpr, Refutation,
    ResidueCert, TableCert, UnknownReason, Verdict, degree_bound, prove_poly_identity,
    verify_equiv, verify_identity,
};

#[test]
fn table_cert_missing_variables_is_rejected() {
    let lhs = Expr::Var("a".into());
    let rhs = Expr::Var("b".into());
    let forged = Verdict::Proven(Certificate::Table(TableCert {
        vars: vec![],
        alg: Algebra::Kleene,
        lhs: lhs.clone(),
        rhs: rhs.clone(),
        points: 1,
    }));
    assert_eq!(
        verify_equiv(&forged, &lhs, &rhs, Algebra::Kleene, 100),
        Err(CertError::StatementMismatch)
    );
}

#[test]
fn table_cert_duplicate_variables_is_rejected() {
    let lhs = Expr::Var("a".into());
    let rhs = Expr::Var("a".into());
    let forged = Verdict::Proven(Certificate::Table(TableCert {
        vars: vec!["a".into(), "a".into()],
        alg: Algebra::Kleene,
        lhs: lhs.clone(),
        rhs: rhs.clone(),
        points: 9,
    }));
    assert_eq!(
        verify_equiv(&forged, &lhs, &rhs, Algebra::Kleene, 100),
        Err(CertError::StatementMismatch)
    );
}

#[test]
fn witness_rhs_mismatch_is_rejected() {
    let lhs = Expr::Var("a".into());
    let rhs = Expr::Var("b".into());
    let bad_witness = Verdict::Refuted(Refutation::Assignment(AssignmentWitness {
        vars: vec!["a".into(), "b".into()],
        values: vec![Ternary::True, Ternary::False],
        lhs: Ternary::True,
        rhs: Ternary::Unknown,
    }));
    assert_eq!(
        verify_equiv(&bad_witness, &lhs, &rhs, Algebra::Kleene, 100),
        Err(CertError::WitnessValueMismatch {
            recorded: Ternary::Unknown,
            actual: Ternary::False,
        })
    );
}

#[test]
fn gf3_degree_bound_saturates_instead_of_overflowing() {
    let lhs = PolyExpr::pow(PolyExpr::X, usize::MAX);
    let rhs = PolyExpr::plus(lhs.clone(), PolyExpr::X);
    assert_eq!(degree_bound(&lhs, &rhs), usize::MAX);

    let plan = ModulusPlan::new(vec![Poly::x()]).unwrap();
    assert_eq!(
        prove_poly_identity(&lhs, &rhs, &plan),
        Verdict::Unknown(UnknownReason::DegreeBound {
            need: usize::MAX,
            have: 1,
        })
    );
    let forged = Verdict::Proven(Certificate::Residue(ResidueCert {
        lhs: lhs.clone(),
        rhs: rhs.clone(),
        moduli: vec![Poly::x()],
        lhs_res: vec![Poly::zero()],
        rhs_res: vec![Poly::zero()],
    }));
    assert_eq!(
        verify_identity(&forged, &lhs, &rhs),
        Err(CertError::DegreeBound {
            need: usize::MAX,
            have: 1,
        })
    );
}

#[test]
fn gf2_degree_bound_saturates_and_const_rejects_out_of_range() {
    let field = Gf2::new(2).unwrap();
    let big = Poly2Expr::pow(Poly2Expr::pow(Poly2Expr::X, u32::MAX), u32::MAX);
    let big = Poly2Expr::pow(big, 2);
    let rhs = Poly2Expr::plus(big.clone(), Poly2Expr::X);
    assert_eq!(degree_bound2(&big, &rhs), usize::MAX);
    let plan = Plan2::new(field, vec![Poly2::x(field)]).unwrap();
    assert_eq!(
        prove_poly2_identity(field, &big, &rhs, &plan).unwrap(),
        Verdict2::Unknown(Unknown2::DegreeBound {
            need: usize::MAX,
            have: 1,
        })
    );
    let forged = ResidueCert2 {
        moduli: vec![Poly2::x(field)],
        lhs_res: vec![Poly2::zero(field)],
        rhs_res: vec![Poly2::zero(field)],
    };
    assert_eq!(
        verify_residue_cert2(&forged, field, &big, &rhs),
        Err(Cert2Error::DegreeBound {
            need: usize::MAX,
            have: 1,
        })
    );
    assert!(matches!(
        prove_poly2_identity(field, &Poly2Expr::Const(5), &Poly2Expr::Const(0), &plan),
        Err(Gf2Error::Coefficient { .. })
    ));
    assert!(matches!(
        Poly2Expr::Const(5).eval(field),
        Err(Gf2Error::Coefficient { .. })
    ));
}
