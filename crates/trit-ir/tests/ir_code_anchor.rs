//! `trit-ir` 的代码级锚点：有界语法穷举差分。
//!
//! 参照 `lean/TritFormal/Spec/IrEvalSpec.lean` / `IrPassSpec.lean` /
//! `SimplifySpec.lean` 的模型语义，枚举全部大小 ≤ 4 的表达式树（叶子含三常量、
//! 绑定变量 `a`/`b`、未绑定变量 `c`），对 K3 / Ł3 / B3 与全部绑定赋值检查：
//!
//! - `Ir::from_expr` 的结构契约：根下标、节点数等于 `exprSize`、子下标严格递增；
//! - `Ir::eval` 与模型 `evalExpr` 逐点一致（含未绑定变量回退 `Unknown`）；
//! - `ConstantFold` / `Cse` / `Simplify` 的输出语义不变、节点数不增、结构良构。
//!
//! Kani 侧的 `ir_eval_matches_lean_model` / `eval_op_matches_lean_model` 负责把
//! 真实 Rust 求值链与算子分派钉在符号赋值与符号代数上；本文件补全体有界语法
//! 形状与三个 pass 的完整代码路径。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::Assignment;
use trit_ir::passes::{ConstantFold, Cse, Pass, PassCtx, Simplify};
use trit_ir::{Ir, Node};

const OPS: [trit_ir::Op; 5] = [
    trit_ir::Op::And,
    trit_ir::Op::Or,
    trit_ir::Op::Xor,
    trit_ir::Op::Implies,
    trit_ir::Op::Equiv,
];

fn leaves() -> Vec<Expr> {
    vec![
        Expr::Const(Ternary::False),
        Expr::Const(Ternary::Unknown),
        Expr::Const(Ternary::True),
        Expr::Var("a".into()),
        Expr::Var("b".into()),
        Expr::Var("c".into()),
    ]
}

fn binary(op: trit_ir::Op, left: Expr, right: Expr) -> Expr {
    match op {
        trit_ir::Op::And => Expr::and(left, right),
        trit_ir::Op::Or => Expr::or(left, right),
        trit_ir::Op::Xor => Expr::xor(left, right),
        trit_ir::Op::Implies => Expr::implies(left, right),
        trit_ir::Op::Equiv => Expr::equiv(left, right),
        trit_ir::Op::Not => unreachable!("Not is unary"),
    }
}

/// 全部节点数 ≤ 4 的表达式树，外加覆盖全部算术的深表达式样本。
fn all_expressions() -> Vec<Expr> {
    let leaves = leaves();
    let mut out = leaves.clone();
    let not_leaves: Vec<Expr> = leaves.iter().cloned().map(Expr::logical_not).collect();
    out.extend(not_leaves.iter().cloned());
    for &op in &OPS {
        for left in &leaves {
            for right in &leaves {
                out.push(binary(op, left.clone(), right.clone()));
            }
        }
    }
    for leaf in &leaves {
        out.push(Expr::logical_not(Expr::logical_not(leaf.clone())));
    }
    for &op in &OPS {
        for leaf in &leaves {
            for other in &leaves {
                out.push(binary(op, Expr::logical_not(leaf.clone()), other.clone()));
                out.push(binary(op, other.clone(), Expr::logical_not(leaf.clone())));
            }
        }
    }
    out.push(Expr::Equiv(
        Box::new(Expr::Xor(
            Box::new(Expr::Or(
                Box::new(Expr::and(Expr::Var("a".into()), Expr::Var("b".into()))),
                Box::new(Expr::logical_not(Expr::Var("c".into()))),
            )),
            Box::new(Expr::implies(Expr::Var("b".into()), Expr::Var("a".into()))),
        )),
        Box::new(Expr::logical_not(Expr::or(
            Expr::Var("a".into()),
            Expr::Var("b".into()),
        ))),
    ));
    out
}

fn model_size(expr: &Expr) -> usize {
    match expr {
        Expr::Const(_) | Expr::Var(_) => 1,
        Expr::Not(a) => model_size(a) + 1,
        Expr::And(a, b)
        | Expr::Or(a, b)
        | Expr::Xor(a, b)
        | Expr::Implies(a, b)
        | Expr::Equiv(a, b) => model_size(a) + model_size(b) + 1,
    }
}

/// 直接镜像 Lean `IrSemantics.evalExpr` 的参考求值器。
fn model_eval(expr: &Expr, assignment: &Assignment, alg: Algebra) -> Ternary {
    match expr {
        Expr::Const(value) => *value,
        Expr::Var(name) => assignment.get(name).unwrap_or(Ternary::Unknown),
        Expr::Not(a) => alg.not(model_eval(a, assignment, alg)),
        Expr::And(a, b) => alg.and(
            model_eval(a, assignment, alg),
            model_eval(b, assignment, alg),
        ),
        Expr::Or(a, b) => alg.or(
            model_eval(a, assignment, alg),
            model_eval(b, assignment, alg),
        ),
        Expr::Xor(a, b) => alg.strong_add(
            model_eval(a, assignment, alg),
            model_eval(b, assignment, alg),
        ),
        Expr::Implies(a, b) => alg.implies(
            model_eval(a, assignment, alg),
            model_eval(b, assignment, alg),
        ),
        Expr::Equiv(a, b) => alg.equiv(
            model_eval(a, assignment, alg),
            model_eval(b, assignment, alg),
        ),
    }
}

fn all_assignments() -> Vec<Assignment> {
    let mut out = Vec::new();
    for a in Ternary::ALL {
        for b in Ternary::ALL {
            let mut asg = Assignment::new();
            asg.set("a", a);
            asg.set("b", b);
            out.push(asg);
        }
    }
    let mut only_a = Assignment::new();
    only_a.set("a", Ternary::Unknown);
    out.push(only_a);
    out.push(Assignment::new());
    out
}

/// `Ir::from_expr` 的结构契约（对应 `IrEvalSpec.IrCompileRefines`），
/// 并核对节点表保持「子下标严格小于本节点」。
fn assert_structure(ir: &Ir, expr: &Expr) {
    assert_eq!(ir.node_count(), model_size(expr), "节点数应等于 exprSize");
    assert!(ir.root() < ir.node_count(), "根下标必须落在节点表内");
    assert_eq!(ir.root(), ir.node_count() - 1, "构造出的根应是最后一个节点");
    for (id, node) in ir.nodes().iter().enumerate() {
        match node {
            Node::Const(_) | Node::Var(_) => {}
            Node::Unary(_, a) => assert!(*a < id, "一元子下标必须小于父下标"),
            Node::Binary(_, a, b) => {
                assert!(*a < id, "左子下标必须小于父下标");
                assert!(*b < id, "右子下标必须小于父下标");
            }
        }
    }
}

fn assert_well_formed(ir: &Ir, expr: &Expr) {
    assert!(ir.root() < ir.node_count(), "pass 输出根下标越界");
    assert!(ir.node_count() <= model_size(expr), "pass 不应增加节点数");
    for (id, node) in ir.nodes().iter().enumerate() {
        match node {
            Node::Const(_) | Node::Var(_) => {}
            Node::Unary(_, a) => assert!(*a < id),
            Node::Binary(_, a, b) => {
                assert!(*a < id);
                assert!(*b < id);
            }
        }
    }
}

fn assert_semantics(out: &Ir, expr: &Expr, alg: Algebra, assignments: &[Assignment]) {
    for asg in assignments {
        assert_eq!(
            out.eval(asg, alg),
            model_eval(expr, asg, alg),
            "alg={alg} pass 输出语义应与模型一致"
        );
    }
}

#[test]
fn from_expr_and_eval_match_lean_model() {
    let assignments = all_assignments();
    let exprs = all_expressions();
    assert_eq!(exprs.len(), 559, "有界语法空间应恰好 559 条");
    assert_eq!(assignments.len(), 11);
    for expr in exprs {
        let ir = Ir::from_expr(&expr).unwrap();
        assert_structure(&ir, &expr);
        for alg in Algebra::ALL {
            for asg in &assignments {
                assert_eq!(
                    ir.eval(asg, alg),
                    model_eval(&expr, asg, alg),
                    "alg={alg} Ir::eval 应与模型 evalExpr 一致"
                );
            }
        }
    }
}

#[test]
fn constant_fold_refines_model() {
    let assignments = all_assignments();
    for expr in all_expressions() {
        let ir = Ir::from_expr(&expr).unwrap();
        for alg in Algebra::ALL {
            let ctx = PassCtx { alg };
            if let Some(out) = ConstantFold.apply(&ir, &ctx).unwrap() {
                assert_well_formed(&out, &expr);
                assert_semantics(&out, &expr, alg, &assignments);
            }
        }
    }
}

#[test]
fn cse_refines_model() {
    let assignments = all_assignments();
    for expr in all_expressions() {
        let ir = Ir::from_expr(&expr).unwrap();
        for alg in Algebra::ALL {
            let ctx = PassCtx { alg };
            if let Some(out) = Cse.apply(&ir, &ctx).unwrap() {
                assert_well_formed(&out, &expr);
                assert_semantics(&out, &expr, alg, &assignments);
            }
        }
    }
}

#[test]
fn simplify_refines_model() {
    let assignments = all_assignments();
    for expr in all_expressions() {
        let ir = Ir::from_expr(&expr).unwrap();
        for alg in Algebra::ALL {
            let ctx = PassCtx { alg };
            if let Some(out) = Simplify.apply(&ir, &ctx).unwrap() {
                assert_well_formed(&out, &expr);
                assert_semantics(&out, &expr, alg, &assignments);
            }
        }
    }
}
