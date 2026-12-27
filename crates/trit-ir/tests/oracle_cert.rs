use trit_core::algebra::Algebra;
use trit_core::parser::Parser;
use trit_ir::Ir;
use trit_ir::oracle::{CertifiedIrEquivalence, equivalent};
use trit_ir::passes::{ConstantFold, Cse, Pipeline, Simplify};

fn ir(text: &str) -> Ir {
    Ir::from_expr(&Parser::parse(text).expect("测试表达式应可解析")).expect("应可构造成 IR")
}

#[test]
fn ir_oracle_attaches_recheckable_certificate() {
    for alg in Algebra::ALL {
        let a = ir("a & (b | c)");
        let b = ir("(a & b) | (a & c)");
        let answer = equivalent(&a, &b, alg).expect("IR 等价 oracle 不应报错");
        let cert = match answer {
            CertifiedIrEquivalence::Equivalent(cert) => cert,
            CertifiedIrEquivalence::Different(_) => panic!("分配律在 {alg:?} 下应等价"),
        };
        let stats = cert.verify().expect("证书应可独立复算");
        assert!(stats.additions > 0);
        assert!(cert.to_drat_text().contains('0'));
    }
}

#[test]
fn ir_oracle_returns_counterexample_for_inequivalent_ir() {
    for alg in Algebra::ALL {
        let a = ir("a & b");
        let b = ir("a | b");
        match equivalent(&a, &b, alg).expect("IR 等价 oracle 不应报错") {
            CertifiedIrEquivalence::Equivalent(_) => panic!("a&b 与 a|b 不应等价"),
            CertifiedIrEquivalence::Different(result) => {
                assert!(!result.equivalent);
                assert!(result.counterexample_assignment.is_some());
            }
        }
    }
}

#[test]
fn verified_pipeline_uses_certified_sat_oracle() {
    let input = ir("(a & b) | (a & b)");
    let pipeline = Pipeline::new(Algebra::Kleene)
        .with(Cse)
        .with(ConstantFold)
        .with(Simplify);
    let (output, reports) = pipeline
        .run_verified(&input)
        .expect("带证书复核的管道应通过");
    assert_eq!(reports.len(), 3);
    assert!(output.node_count() <= input.node_count());
}
