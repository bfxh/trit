//! `vm` 的解释器不变量：三值连接词的九格、空栈口径、分叉与截断。
//!
//! 拆出单独文件只为守住 800 行/文件的棘轮上限，不含任何生产代码。

use super::*;

#[test]
fn masking_through_unknown_is_definite() {
    let program = [
        Op::Push(Ternary::Unknown),
        Op::Push(Ternary::False),
        Op::And,
        Op::Halt,
    ];
    let report = run(&program, Limits::default());
    assert_eq!(report.verdict(), Some(Ternary::False));
    assert_eq!(report.paths, 1);
    assert!(!report.truncated);
}

#[test]
fn kleene_cannot_see_reconvergent_correlation() {
    let program = [
        Op::Push(Ternary::Unknown),
        Op::Dup,
        Op::Not,
        Op::And,
        Op::Halt,
    ];
    let report = run(&program, Limits::default());
    assert_eq!(report.verdict(), Some(Ternary::Unknown));
}

#[test]
fn branch_on_unknown_forks_but_agrees() {
    let program = [
        Op::Push(Ternary::Unknown),
        Op::Jz(5),
        Op::Push(Ternary::True),
        Op::Halt,
        Op::Halt,
        Op::Push(Ternary::True),
        Op::Halt,
    ];
    let report = run(&program, Limits::default());
    assert_eq!(report.verdict(), Some(Ternary::True));
    assert_eq!(report.paths, 2);
    assert_eq!(report.outputs[&Ternary::True], 2);
}

#[test]
fn branch_on_unknown_with_different_outputs_is_ambiguous() {
    let program = [
        Op::Push(Ternary::Unknown),
        Op::Jz(5),
        Op::Push(Ternary::True),
        Op::Halt,
        Op::Halt,
        Op::Push(Ternary::False),
        Op::Halt,
    ];
    let report = run(&program, Limits::default());
    assert_eq!(report.verdict(), None);
    assert_eq!(report.outputs.len(), 2);
    assert!(report.outputs.contains_key(&Ternary::True));
    assert!(report.outputs.contains_key(&Ternary::False));
}

#[test]
fn known_branch_does_not_fork() {
    let program = [
        Op::Push(Ternary::False),
        Op::Jz(5),
        Op::Push(Ternary::True),
        Op::Halt,
        Op::Halt,
        Op::Push(Ternary::False),
        Op::Halt,
    ];
    let report = run(&program, Limits::default());
    assert_eq!(report.verdict(), Some(Ternary::False));
    assert_eq!(report.paths, 1);
}

#[test]
fn infinite_loop_is_reported_as_truncated_not_guessed() {
    let program = [Op::Jmp(0)];
    let report = run(
        &program,
        Limits {
            max_steps: 50,
            max_paths: 8,
        },
    );
    assert!(report.truncated);
    assert!(!report.halted);
    assert_eq!(report.verdict(), None);
}

#[test]
fn path_budget_stops_forking() {
    let program = [
        Op::Push(Ternary::Unknown),
        Op::Jz(6),
        Op::Push(Ternary::Unknown),
        Op::Jz(6),
        Op::Push(Ternary::True),
        Op::Halt,
        Op::Push(Ternary::True),
        Op::Halt,
    ];
    let report = run(
        &program,
        Limits {
            max_steps: 100,
            max_paths: 2,
        },
    );
    assert!(report.truncated);
    assert!(report.paths <= 2);
}

#[test]
fn ternary_connectives_cover_all_nine_cells() {
    // 三值的三个连接词就是三张 9 格表。任何一格错了，"在 X 下仍能确定"
    // 这条能力就变成了错误的确定性——比直接返回 X 更危险。
    use Ternary::{False as F, True as T, Unknown as X};
    let table = [F, X, T];
    for a in table {
        for b in table {
            // 与：F 吸收（含 X&F=F）；T&T 才 T；其余 X。
            let expect_and = match (a, b) {
                (F, _) | (_, F) => F,
                (T, T) => T,
                _ => X,
            };
            // 或：T 吸收；只有 F∨F 才是 F。
            let expect_or = match (a, b) {
                (T, _) | (_, T) => T,
                (F, F) => F,
                _ => X,
            };
            // 异或：X 传染；同号为 F，异号为 T。
            let expect_xor = match (a, b) {
                (X, _) | (_, X) => X,
                (T, T) | (F, F) => F,
                _ => T,
            };
            let program = |op| {
                run(&[Op::Push(a), Op::Push(b), op, Op::Halt], Limits::default())
                    .verdict()
                    .expect("单路径必须给出结论")
            };
            assert_eq!(program(Op::And), expect_and, "AND {a:?},{b:?}");
            assert_eq!(program(Op::Or), expect_or, "OR {a:?},{b:?}");
            assert_eq!(program(Op::Xor), expect_xor, "XOR {a:?},{b:?}");
        }
    }
    // 取反：只有 X 保持 X。
    for value in table {
        let expect = match value {
            F => T,
            T => F,
            X => X,
        };
        assert_eq!(
            run(&[Op::Push(value), Op::Not, Op::Halt], Limits::default())
                .verdict()
                .expect("单路径"),
            expect,
            "NOT {value:?}"
        );
    }
}

#[test]
fn stack_underflow_truncates_instead_of_panicking() {
    // 解释器跑的是外部给的字节码：栈不够只能算"这一趟没跑完"，
    // 不能崩，否则一份坏程序就能把审计进程带走。
    for program in [
        vec![Op::Not, Op::Halt],
        vec![Op::Push(Ternary::True), Op::And, Op::Halt],
        vec![Op::Dup, Op::Halt],
        vec![Op::Jz(0)],
    ] {
        let report = run(&program, Limits::default());
        assert!(report.truncated, "应判为截断：{program:?}");
        assert!(!report.halted);
        assert_eq!(report.verdict(), None, "截断时不能给出结论");
    }
}

#[test]
fn halt_with_an_empty_stack_is_truncation() {
    // 空栈停机与 DUP/JZ/二元运算空栈同口径：这一趟没跑完，
    // 不能伪造一个 Unknown 结论——那会把"坏程序"洗成"确定地不知道"。
    let report = run(&[Op::Halt], Limits::default());
    assert!(report.truncated);
    assert!(!report.halted);
    assert!(report.outputs.is_empty());
    assert_eq!(report.verdict(), None);
}

#[test]
fn falling_off_the_end_of_the_program_is_truncation() {
    // 没有 Halt 的程序：走到末尾仍然没有结论 ⇒ 截断（而不是"默认返回 X"）。
    let report = run(&[Op::Push(Ternary::True)], Limits::default());
    assert!(report.truncated);
    assert!(report.outputs.is_empty());
    assert_eq!(report.verdict(), None);
}

#[test]
fn a_truncated_run_never_claims_a_verdict_even_with_one_output() {
    // 关键：截断优先于"只有一个输出"。已经见过的路径全指向 T，
    // 但没走到的路径可能指向别的——此时说"结论是 T"就是作弊。
    let program = [
        Op::Push(Ternary::Unknown),
        Op::Jz(5),
        Op::Push(Ternary::True),
        Op::Halt,
        Op::Halt,
        Op::Push(Ternary::True),
        Op::Halt,
        Op::Jmp(0),
    ];
    let report = run(
        &program,
        Limits {
            max_steps: 5,
            max_paths: 8,
        },
    );
    assert!(report.truncated, "{report:?}");
    assert!(
        !report.outputs.is_empty(),
        "已经有一条路径停了——这正是最容易误判成结论的情形：{report:?}"
    );
    assert_eq!(report.verdict(), None, "截断时即便只有一个输出也不许下结论");
}

#[test]
fn jumps_terminate_when_a_halt_is_reachable() {
    // 回边本身不是问题：预算够、有出口就应当停。
    let program = [
        Op::Push(Ternary::True), // 0
        Op::Jmp(0),              // 1 不可达
        Op::Halt,                // 2 不可达
    ];
    let report = run(
        &program,
        Limits {
            max_steps: 10,
            max_paths: 4,
        },
    );
    assert!(report.truncated, "这条确实没有出口");

    let program = [
        Op::Push(Ternary::True),  // 0
        Op::Jz(3),                // 1 弹出 True，顺序落到 2
        Op::Push(Ternary::False), // 2
        Op::Halt,                 // 3 停：栈顶是 False
        Op::Halt,                 // 4 走不到
    ];
    let report = run(&program, Limits::default());
    assert!(!report.truncated, "有出口就该停：{report:?}");
    assert_eq!(
        report.verdict(),
        Some(Ternary::False),
        "Jz 弹出条件后顺序执行，Halt 报告栈顶的 False"
    );
    assert_eq!(report.paths, 1, "已知条件不分叉");
}

#[test]
fn dup_and_swap_free_arithmetic_stays_consistent() {
    // (X & 1) | (X & 0)：左支 X、右支 F ⇒ X。栈机必须算对。
    let program = [
        Op::Push(Ternary::Unknown),
        Op::Dup,
        Op::Push(Ternary::True),
        Op::And,
        Op::Push(Ternary::Unknown),
        Op::Push(Ternary::False),
        Op::And,
        Op::Or,
        Op::Halt,
    ];
    let report = run(&program, Limits::default());
    assert_eq!(report.verdict(), Some(Ternary::Unknown));
    assert_eq!(report.paths, 1, "这里没有分叉，只有三值运算");
}
