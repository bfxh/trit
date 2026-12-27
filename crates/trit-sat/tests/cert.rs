use std::collections::HashSet;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::parser::Parser;
use trit_eval::eval::eval;

use trit_sat::cert::{
    CertError, CertLimits, Cnf, DratProof, ProofStep, equivalent_symbolic_certified, verify_drat,
};
use trit_sat::symbolic::equivalent_symbolic;

fn parse(src: &str) -> Expr {
    Parser::parse(src).expect("测试表达式应可解析")
}

#[test]
fn certified_equivalent_agrees_with_symbolic() {
    let pairs = [
        ("a & b", "b & a"),
        ("a | b", "b | a"),
        ("a ^ b", "b ^ a"),
        ("a => b", "!a | b"),
        ("a ≡ b", "(a => b) & (b => a)"),
        ("a & (b | c)", "(a & b) | (a & c)"),
        ("!(a | b)", "!a & !b"),
        ("a & 0", "0"),
        ("a | X", "X"),
        ("a", "b"),
    ];
    for alg in Algebra::ALL {
        for (left, right) in pairs {
            let a = parse(left);
            let b = parse(right);
            let plain = equivalent_symbolic(&a, &b, alg).expect("普通 SAT 不应报错");
            let certified = equivalent_symbolic_certified(&a, &b, alg, &HashSet::new())
                .expect("带证书 SAT 不应报错");
            assert_eq!(
                certified.is_equivalent(),
                plain.equivalent,
                "{alg:?}: {left} vs {right}"
            );
            match certified {
                trit_sat::cert::CertifiedEquivalence::Equivalent(cert) => {
                    let stats = cert.verify().expect("新生成的证书必须能复算");
                    assert!(stats.additions > 0, "非平凡等价应产生证明步骤");
                    assert!(stats.rup_steps + stats.rat_steps > 0);
                    let reparsed = DratProof::parse(&cert.to_drat_text(), CertLimits::default())
                        .expect("证书文本应可重新解析");
                    assert_eq!(&reparsed, cert.proof());
                    verify_drat(cert.cnf(), &reparsed).expect("重新解析后的证书仍应通过");
                }
                trit_sat::cert::CertifiedEquivalence::Different(result) => {
                    assert!(!result.equivalent);
                    assert_eq!(result.counterexample, plain.counterexample);
                    let assignment = result.counterexample_assignment.expect("反例应带赋值");
                    let va = eval(&a, &assignment, alg);
                    let vb = eval(&b, &assignment, alg);
                    assert_ne!(va, vb, "{alg:?}: {left} vs {right}");
                }
            }
        }
    }
}

#[test]
fn certified_sat_assignment_matches_exhaustive() {
    for alg in Algebra::ALL {
        let a = parse("a & b");
        let b = parse("a | b");
        let certified =
            equivalent_symbolic_certified(&a, &b, alg, &HashSet::new()).expect("判定不应报错");
        match certified {
            trit_sat::cert::CertifiedEquivalence::Different(result) => {
                let assignment = result.counterexample_assignment.expect("不等价要有反例");
                assert_ne!(eval(&a, &assignment, alg), eval(&b, &assignment, alg));
            }
            trit_sat::cert::CertifiedEquivalence::Equivalent(_) => {
                panic!("a&b 与 a|b 在 {alg:?} 下不应等价");
            }
        }
    }
}

#[test]
fn generated_certificate_rejects_tampering() {
    let a = parse("a & (b | c)");
    let b = parse("(a & b) | (a & c)");
    let certified = equivalent_symbolic_certified(&a, &b, Algebra::Kleene, &HashSet::new())
        .expect("等价判定不应报错");
    let cert = match certified {
        trit_sat::cert::CertifiedEquivalence::Equivalent(cert) => cert,
        _ => panic!("应当等价"),
    };
    let bad = DratProof::parse("1 0\n0\n", CertLimits::default()).expect("格式合法");
    assert!(matches!(
        verify_drat(cert.cnf(), &bad),
        Err(CertError::InvalidProofStep { .. }) | Err(CertError::MissingEmptyClause)
    ));

    let mut tampered: Vec<Vec<i32>> = cert.cnf().clauses().to_vec();
    tampered.pop().expect("CNF 不应为空");
    let tampered_cnf = Cnf::new(cert.cnf().num_vars(), tampered).expect("CNF 仍合法");
    assert!(verify_drat(&tampered_cnf, cert.proof()).is_err());
}

#[test]
fn rup_units_and_empty_clause_pass() {
    let cnf =
        Cnf::new(2, vec![vec![1, 2], vec![-1, 2], vec![1, -2], vec![-1, -2]]).expect("CNF 合法");
    let proof = DratProof::parse("1 0\n2 0\n0\n", CertLimits::default()).expect("DRAT 合法");
    let stats = verify_drat(&cnf, &proof).expect("RUP 证明应通过");
    assert_eq!(stats.additions, 3);
    assert_eq!(stats.rup_steps, 3);
    assert_eq!(stats.rat_steps, 0);
}

#[test]
fn rat_vacuous_step_and_deletion_are_supported() {
    let cnf =
        Cnf::new(3, vec![vec![1, 2], vec![-1, 2], vec![1, -2], vec![-1, -2]]).expect("CNF 合法");
    let proof =
        DratProof::parse("3 0\nd 3 0\n1 0\n2 0\n0\n", CertLimits::default()).expect("DRAT 合法");
    let stats = verify_drat(&cnf, &proof).expect("含 RAT 与删除的证明应通过");
    assert_eq!(stats.additions, 4);
    assert_eq!(stats.deletions, 1);
    assert_eq!(stats.rat_steps, 1);
    assert_eq!(stats.rup_steps, 3);
}

#[test]
fn non_rup_non_rat_step_is_rejected() {
    let cnf = Cnf::new(2, vec![vec![1, 2]]).expect("CNF 合法");
    let proof = DratProof::parse("-1 0\n", CertLimits::default()).expect("DRAT 格式合法");
    assert_eq!(
        verify_drat(&cnf, &proof),
        Err(CertError::InvalidProofStep { step: 0 })
    );
}

#[test]
fn deleting_clause_does_not_create_fake_unsat() {
    let cnf =
        Cnf::new(2, vec![vec![1, 2], vec![-1, 2], vec![1, -2], vec![-1, -2]]).expect("CNF 合法");
    let proof = DratProof::parse(
        "d 1 2 0\nd -1 2 0\nd 1 -2 0\nd -1 -2 0\n0\n",
        CertLimits::default(),
    )
    .expect("DRAT 格式合法");
    assert_eq!(
        verify_drat(&cnf, &proof),
        Err(CertError::InvalidProofStep { step: 4 })
    );
}

#[test]
fn proof_parser_roundtrip_and_limits() {
    let proof = DratProof::parse("c 注释\n1 -2 0\nd 3 0\n-4 0\n0\n", CertLimits::default())
        .expect("DRAT 合法");
    assert_eq!(
        proof.steps(),
        &[
            ProofStep::Add(vec![1, -2]),
            ProofStep::Delete(vec![3]),
            ProofStep::Add(vec![-4]),
            ProofStep::Add(vec![]),
        ]
    );
    assert_eq!(
        DratProof::parse(&proof.to_text(), CertLimits::default()),
        Ok(proof)
    );

    assert!(matches!(
        DratProof::parse(
            "1 0\n",
            CertLimits {
                max_steps: 0,
                ..CertLimits::default()
            }
        ),
        Err(CertError::TooManySteps { .. })
    ));
    assert!(matches!(
        DratProof::parse(
            "1 2 0\n",
            CertLimits {
                max_clause_len: 1,
                ..CertLimits::default()
            }
        ),
        Err(CertError::ClauseTooLong { .. })
    ));
    assert!(matches!(
        DratProof::parse(
            "1 2 0\n",
            CertLimits {
                max_total_lits: 1,
                ..CertLimits::default()
            }
        ),
        Err(CertError::TooManyLiterals { .. })
    ));
    assert!(matches!(
        DratProof::parse("1 2\n", CertLimits::default()),
        Err(CertError::BadFormat(_))
    ));
}

#[test]
fn malformed_cnf_and_out_of_range_vars_are_rejected() {
    assert!(matches!(
        Cnf::new(2, vec![vec![0]]),
        Err(CertError::BadFormat(_))
    ));
    assert!(matches!(
        Cnf::new(2, vec![vec![3]]),
        Err(CertError::VarOutOfRange {
            var: 3,
            num_vars: 2
        })
    ));
    let cnf = Cnf::new(2, vec![vec![1, 2]]).expect("CNF 合法");
    let proof = DratProof::parse("3 0\n", CertLimits::default()).expect("DRAT 格式合法");
    assert_eq!(
        verify_drat(&cnf, &proof),
        Err(CertError::VarOutOfRange {
            var: 3,
            num_vars: 2
        })
    );
    assert!(cnf.to_dimacs().contains("p cnf 2 1"));
    assert!(cnf.to_dimacs().contains("1 2 0"));
}
