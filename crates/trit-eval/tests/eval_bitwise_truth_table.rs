//! `trit-eval` 标量求值与位并行求值的全赋值对拍 + 毒值 witness。

use trit_core::algebra::Algebra;
use trit_core::bits::{Evaluator, TriBit};
use trit_core::parser::Parser;
use trit_core::value::Ternary;
use trit_eval::{Assignment, VarMap, decode_assignment, eval, eval_bitwise};

fn vars() -> Vec<String> {
    vec!["a".to_string(), "b".to_string(), "c".to_string()]
}

#[test]
fn scalar_and_bitwise_agree_on_all_27_assignments_for_all_algebras() {
    let expr = Parser::parse("(a & b) | (!a & c)").unwrap();
    let names = vars();
    for alg in Algebra::ALL {
        let mut evaluator = Evaluator::new(alg);
        let mut map = VarMap::new();
        for name in &names {
            let index = evaluator.declare(name.clone());
            map.insert(name.clone(), index);
        }
        assert_eq!(evaluator.assignment_count().unwrap(), 27);
        let planes = evaluator.chunk_planes(0).unwrap();
        let bits = eval_bitwise(&expr, &planes, &map, alg);
        for index in 0..27u64 {
            let assignment = decode_assignment(index, &names);
            assert_eq!(
                eval(&expr, &assignment, alg),
                bits.get(index as u32),
                "alg={alg} index={index}"
            );
        }
    }
}

#[test]
fn poison_unknown_is_not_collapsed_by_scalar_or_bitwise_eval() {
    let expr = Parser::parse("a & 0").unwrap();
    let mut assignment = Assignment::new();
    assignment.set("a", Ternary::Unknown);
    let mut map = VarMap::new();
    map.insert("a".to_string(), 0);
    let planes = [TriBit::UNKNOWN];
    for alg in Algebra::ALL {
        let expected = if alg.is_poisonous() {
            Ternary::Unknown
        } else {
            Ternary::False
        };
        assert_eq!(eval(&expr, &assignment, alg), expected, "scalar alg={alg}");
        assert_eq!(
            eval_bitwise(&expr, &planes, &map, alg).get(0),
            expected,
            "bitwise alg={alg}"
        );
    }
}

#[test]
fn unbound_variable_stays_unknown_in_scalar_and_bitwise_eval() {
    let expr = Parser::parse("missing | 0").unwrap();
    let planes: [TriBit; 0] = [];
    for alg in Algebra::ALL {
        assert_eq!(
            eval(&expr, &Assignment::new(), alg),
            Ternary::Unknown,
            "scalar alg={alg}"
        );
        assert_eq!(
            eval_bitwise(&expr, &planes, &VarMap::new(), alg).get(0),
            Ternary::Unknown,
            "bitwise alg={alg}"
        );
    }
}
