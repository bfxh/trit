//! IR 证书的端到端演示：生成 → 复核；篡改一位、越界下标、变量表不符、超上限都必须判红。

use trit_core::algebra::Algebra;
use trit_core::parser::Parser;
use trit_ir::Ir;
use trit_ir::cert::{self, CertError};

fn ir(text: &str) -> Ir {
    Ir::from_expr(&Parser::parse(text).unwrap()).unwrap()
}

fn flip_first_digit(text: &str) -> String {
    let (head, tail) = text.split_once("truth ").unwrap();
    let mut digits: Vec<char> = tail.trim_end().chars().collect();
    digits[0] = if digits[0] == '0' { '2' } else { '0' };
    format!("{head}truth {}\n", digits.into_iter().collect::<String>())
}

#[test]
fn cert_round_trips_and_checks() {
    let ir = ir("(a & b) | (a & c) | (b & c)");
    for alg in Algebra::ALL {
        let text = cert::render(&ir, alg).unwrap();
        assert!(text.starts_with(cert::HEADER), "{text}");
        assert!(
            text.contains(&format!("nodes {}", ir.node_count())),
            "{text}"
        );
        let report = cert::check(&text).unwrap();
        assert_eq!(report.algebra, alg);
        assert_eq!(report.vars, vec!["a", "b", "c"]);
        assert_eq!(report.nodes, ir.node_count());
        assert_eq!(report.root, ir.node_count() - 1);
        assert_eq!(report.assignments, 27);
    }
}

#[test]
fn tampered_digit_is_rejected() {
    let text = cert::render(&ir("(a & b) | c"), Algebra::Kleene).unwrap();
    let tampered = flip_first_digit(&text);
    match cert::check(&tampered) {
        Err(CertError::Mismatch { index, .. }) => assert_eq!(index, 0),
        other => panic!("篡改一位必须判红，实际 {other:?}"),
    }
}

#[test]
fn self_referencing_node_is_rejected() {
    let text = "\
# trit-ir-cert 1
algebra k3
vars a
nodes 2
0 var a
1 not 1
root 1
truth 21
";
    match cert::check(text) {
        Err(CertError::Node { index, .. }) => assert_eq!(index, 1),
        other => panic!("自引用节点必须判红，实际 {other:?}"),
    }
}

#[test]
fn var_table_must_match_the_dag() {
    let text = "\
# trit-ir-cert 1
algebra k3
vars a b
nodes 1
0 var a
root 0
truth 000
";
    match cert::check(text) {
        Err(CertError::Vars { declared, actual }) => {
            assert_eq!(declared, vec!["a", "b"]);
            assert_eq!(actual, vec!["a"]);
        }
        other => panic!("变量表不符必须判红，实际 {other:?}"),
    }
}

#[test]
fn too_many_vars_is_refused_instead_of_sampled() {
    let nine = ir("a & (b | c) & (d | e) & (f | g) & (h | i)");
    assert_eq!(nine.variables().len(), 9);
    match cert::render(&nine, Algebra::Kleene) {
        Err(CertError::TooManyVars { vars, limit }) => {
            assert_eq!(vars, 9);
            assert_eq!(limit, 8);
        }
        other => panic!("9 变量必须拒绝，实际 {other:?}"),
    }
}
