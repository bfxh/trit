//! `.tspec` 示例的端到端复核：解析 -> IR -> 3^n 枚举。

use trit_ir::spec::{self, SpecError};

const DEMO: &str = include_str!("../examples/maj3.tspec");

#[test]
fn demo_checks_all_assignments() {
    let report = spec::check(DEMO).expect("maj3.tspec 应当等价");
    assert_eq!(report.circuit, "maj3");
    assert_eq!(report.inputs, 3);
    assert_eq!(report.assignments, 27);
}

#[test]
fn renamed_inputs_are_substituted() {
    let text = "\
algebra k3
circuit maj3(a, b, c) -> t {
  t = (a & b) | (a & c) | (b & c)
}
assert equiv maj3(p, q, r) = (p | q) & (p | r) & (q | r)
";
    let report = spec::check(text).expect("改名后的 maj3 仍应等价");
    assert_eq!(report.assignments, 27);
}

#[test]
fn broken_assertion_reports_counterexample() {
    let text = DEMO.replace("(a | b) & (a | c) & (b | c)", "a & b");
    match spec::check(&text) {
        Err(SpecError::NotEquivalent { witness, .. }) => {
            assert_eq!(witness.assignment.len(), 3);
        }
        other => panic!("应当给出反例，实际 {other:?}"),
    }
}

#[test]
fn too_many_variables_is_an_error() {
    let ins = (0..9)
        .map(|i| format!("v{i}"))
        .collect::<Vec<_>>()
        .join(", ");
    let expr = (0..9)
        .map(|i| format!("v{i}"))
        .collect::<Vec<_>>()
        .join(" & ");
    let text =
        format!("circuit big({ins}) -> t {{\n  t = {expr}\n}}\nassert equiv big({ins}) = {expr}\n");
    match spec::check(&text) {
        Err(SpecError::TooManyVars { vars, limit, .. }) => {
            assert_eq!(vars, 9);
            assert_eq!(limit, 8);
        }
        other => panic!("应当拒绝 9 变量，实际 {other:?}"),
    }
}
