//! `trit-core::limits` 的代码级锚点：把 Rust `check_expr` / `check_vars` /
//! `checked_pow3` / `Limits::default` 与 `LimitsSpec` / `LimitsRefines` 对拍。

use trit_core::ast::Expr;
use trit_core::{LimitError, Limits, Parser, check_expr, check_vars, checked_pow3};

fn model_depth(e: &Expr) -> usize {
    match e {
        Expr::Const(_) | Expr::Var(_) => 1,
        Expr::Not(a) => model_depth(a) + 1,
        Expr::And(a, b)
        | Expr::Or(a, b)
        | Expr::Xor(a, b)
        | Expr::Implies(a, b)
        | Expr::Equiv(a, b) => model_depth(a).max(model_depth(b)) + 1,
    }
}

fn model_nodes(e: &Expr) -> usize {
    match e {
        Expr::Const(_) | Expr::Var(_) => 1,
        Expr::Not(a) => model_nodes(a) + 1,
        Expr::And(a, b)
        | Expr::Or(a, b)
        | Expr::Xor(a, b)
        | Expr::Implies(a, b)
        | Expr::Equiv(a, b) => model_nodes(a) + model_nodes(b) + 1,
    }
}

#[test]
fn core_limits_check_expr_refines_model() {
    for src in ["a", "!!!!a", "a & (b | !c)", "a => (b ≡ c) & X"] {
        let e = Parser::parse(src).unwrap();
        let depth = model_depth(&e);
        let nodes = model_nodes(&e);
        assert_eq!(e.depth(), depth, "{src}");
        assert_eq!(e.node_count(), nodes, "{src}");
        for max_depth in 0..=6 {
            for max_nodes in 0..=12 {
                let limits = Limits {
                    max_depth,
                    max_nodes,
                    ..Limits::default()
                };
                let allowed = depth <= max_depth && nodes <= max_nodes;
                match check_expr(&e, limits) {
                    Ok(()) => assert!(allowed, "{src} d={depth} n={nodes}"),
                    Err(LimitError::Depth { limit }) => {
                        assert_eq!(limit, max_depth);
                        assert!(depth > max_depth, "{src}");
                    }
                    Err(LimitError::Nodes { limit }) => {
                        assert_eq!(limit, max_nodes);
                        assert!(nodes > max_nodes, "{src}");
                    }
                    Err(other) => panic!("unexpected error: {other:?}"),
                }
            }
        }
    }
}

#[test]
fn core_limits_check_vars_and_pow3_refine_model() {
    for src in ["a", "a & (b | !a)", "a & a & a", "0 | X"] {
        let e = Parser::parse(src).unwrap();
        let count = e.variables().len();
        for max_vars in 0..=3 {
            let limits = Limits {
                max_vars,
                ..Limits::default()
            };
            match check_vars(&e, limits) {
                Ok(()) => assert!(count <= max_vars),
                Err(LimitError::Vars { limit }) => {
                    assert_eq!(limit, max_vars);
                    assert!(count > max_vars);
                }
                Err(other) => panic!("unexpected error: {other:?}"),
            }
        }
    }
    let mut expected = 1u64;
    for n in 0..=41usize {
        if n <= 40 {
            assert_eq!(checked_pow3(n), Ok(expected));
            if n < 40 {
                expected = expected.checked_mul(3).unwrap();
            }
        } else {
            assert!(matches!(
                checked_pow3(n),
                Err(LimitError::CountOverflow { vars }) if vars == n
            ));
        }
    }
    assert!(matches!(
        checked_pow3(usize::MAX),
        Err(LimitError::CountOverflow { .. })
    ));
}

#[test]
fn core_limits_defaults_and_boundaries() {
    let d = Limits::default();
    assert_eq!(
        (d.max_depth, d.max_nodes, d.max_vars, d.max_rows),
        (256, 100_000, 12, 1_000_000)
    );
    let e = Parser::parse("a & b & c & d").unwrap();
    let limits = Limits {
        max_depth: model_depth(&e),
        max_nodes: model_nodes(&e),
        ..Limits::default()
    };
    assert!(check_expr(&e, limits).is_ok());
    assert!(matches!(
        check_expr(
            &e,
            Limits {
                max_nodes: limits.max_nodes - 1,
                ..limits
            }
        ),
        Err(LimitError::Nodes { .. })
    ));
    assert!(matches!(
        check_expr(
            &e,
            Limits {
                max_depth: limits.max_depth - 1,
                ..limits
            }
        ),
        Err(LimitError::Depth { .. })
    ));
}
