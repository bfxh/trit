//! `trit-ir` 求值 / 常量折叠核的 Kani 代码级锚点（只在 `cfg(kani)` 下编译）。
//!
//! - `ir_eval_matches_lean_model`：固定一张覆盖 `Const` / `Var` / `Unary(Not)` /
//!   5 种 `Binary` 算子、绑定变量 `a` 与未绑定变量 `b` 的 arena 节点表，让代数
//!   （K3 / Ł3 / B3）与 `a` 的取值符号化（`Not` 作用于符号变量 `a`，全部算子结果汇入根），
//!   断言真实 `Ir::eval` 线性扫描的根读数严格等于 Lean `IrSemantics.evalNode` 语义链；
//! - `eval_op_matches_lean_model`：符号化代数、算子与三值操作数，断言真实
//!   `passes::eval_op` 的 5 个二元分支与代数算子一致，且 `Not` 作为二元算子被拒绝。
//!
//! 说明：Kani 0.68 对 `String::clone` + `Vec` 组合的堆/递归展开开销过大，
//! `Ir::from_expr` 与三个 pass 的完整代码路径由 `tests/ir_code_anchor.rs` 的
//! 有界语法穷举差分覆盖；任意深度语义由 Lean `IrEvalRefines` /
//! `IrPassRefines` / `SimplifyRefines` 承担。
use super::passes::eval_op;
use super::{Ir, IrError, Node, Op};
use trit_core::algebra::Algebra;
use trit_core::value::Ternary;
use trit_eval::Assignment;

fn any_ternary() -> Ternary {
    Ternary::from_index(usize::from(kani::any::<u8>() % 3))
}

fn any_algebra() -> Algebra {
    match kani::any::<u8>() % 3 {
        0 => Algebra::Kleene,
        1 => Algebra::Lukasiewicz,
        _ => Algebra::Bochvar,
    }
}

/// `a` 取任意三值；`b` 故意不绑定，覆盖 `Assignment::get` 返回 `None` 的路径。
fn any_assignment() -> Assignment {
    let mut assignment = Assignment::new();
    assignment.set("a", any_ternary());
    assignment
}

/// `Ir::eval` 与 Lean `evalNode` 语义链逐节点对齐（对应 `IrEvalSpec.IrEvalRefines`）。
#[kani::proof]
fn ir_eval_matches_lean_model() {
    let nodes = vec![
        Node::Const(Ternary::True),
        Node::Const(Ternary::False),
        Node::Var("a".into()),
        Node::Var("b".into()),
        Node::Unary(Op::Not, 2),
        Node::Binary(Op::And, 2, 3),
        Node::Binary(Op::Or, 5, 4),
        Node::Binary(Op::Xor, 6, 0),
        Node::Binary(Op::Implies, 7, 1),
        Node::Binary(Op::Equiv, 8, 6),
    ];
    let ir = Ir::from_parts(nodes, 9);
    let alg = any_algebra();
    let assignment = any_assignment();

    let v0 = Ternary::True;
    let v1 = Ternary::False;
    let v2 = assignment.get("a").unwrap_or(Ternary::Unknown);
    let v3 = assignment.get("b").unwrap_or(Ternary::Unknown);
    let v4 = alg.not(v2);
    let v5 = alg.and(v2, v3);
    let v6 = alg.or(v5, v4);
    let v7 = alg.strong_add(v6, v0);
    let v8 = alg.implies(v7, v1);
    let v9 = alg.equiv(v8, v6);

    assert!(v3 == Ternary::Unknown);
    assert!(ir.eval(&assignment, alg) == v9);
}

/// `ConstantFold` 的算子分派逐分支对齐 Lean `evalOp`；`Not` 不能作为二元算子。
#[kani::proof]
fn eval_op_matches_lean_model() {
    let alg = any_algebra();
    let left = any_ternary();
    let right = any_ternary();
    match kani::any::<u8>() % 6 {
        0 => match eval_op(alg, Op::And, left, right) {
            Ok(got) => assert!(got == alg.and(left, right)),
            Err(_) => panic!("binary And must be accepted"),
        },
        1 => match eval_op(alg, Op::Or, left, right) {
            Ok(got) => assert!(got == alg.or(left, right)),
            Err(_) => panic!("binary Or must be accepted"),
        },
        2 => match eval_op(alg, Op::Xor, left, right) {
            Ok(got) => assert!(got == alg.strong_add(left, right)),
            Err(_) => panic!("binary Xor must be accepted"),
        },
        3 => match eval_op(alg, Op::Implies, left, right) {
            Ok(got) => assert!(got == alg.implies(left, right)),
            Err(_) => panic!("binary Implies must be accepted"),
        },
        4 => match eval_op(alg, Op::Equiv, left, right) {
            Ok(got) => assert!(got == alg.equiv(left, right)),
            Err(_) => panic!("binary Equiv must be accepted"),
        },
        _ => assert!(matches!(
            eval_op(alg, Op::Not, left, right),
            Err(IrError::BadNode { .. })
        )),
    }
}
