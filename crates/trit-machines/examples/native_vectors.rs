//! Generate `lean/TritFormal/NativeVectors.lean` from Rust NTVM-1 golden
//! vectors. The Lean file re-checks every encoded byte and selected runtime
//! result with `decide`, so Rust and Lean cannot drift silently.

use trit_machines::native::{Fault, LANES, Machine, Op, RunReport, Trit, TritWord, decode, encode};

fn trit_expr(t: Trit) -> &'static str {
    match t {
        Trit::Neg => ".neg",
        Trit::Zero => ".zero",
        Trit::Pos => ".pos",
    }
}

fn instr_expr(op: Op) -> String {
    match op {
        Op::Load { dst, addr } => {
            format!("Instr.load ⟨{dst}, by decide⟩ ⟨{addr}, by decide⟩")
        }
        Op::Store { src, addr } => {
            format!("Instr.store ⟨{src}, by decide⟩ ⟨{addr}, by decide⟩")
        }
        Op::Splat { dst, value } => {
            format!("Instr.splat ⟨{dst}, by decide⟩ {}", trit_expr(value))
        }
        Op::Neg { dst, src } => {
            format!("Instr.neg ⟨{dst}, by decide⟩ ⟨{src}, by decide⟩")
        }
        Op::And { dst, a, b } => {
            format!("Instr.band ⟨{dst}, by decide⟩ ⟨{a}, by decide⟩ ⟨{b}, by decide⟩")
        }
        Op::Or { dst, a, b } => {
            format!("Instr.bor ⟨{dst}, by decide⟩ ⟨{a}, by decide⟩ ⟨{b}, by decide⟩")
        }
        Op::Xor { dst, a, b } => {
            format!("Instr.bxor ⟨{dst}, by decide⟩ ⟨{a}, by decide⟩ ⟨{b}, by decide⟩")
        }
        Op::Add3 { dst, a, b } => {
            format!("Instr.add3 ⟨{dst}, by decide⟩ ⟨{a}, by decide⟩ ⟨{b}, by decide⟩")
        }
        Op::Mul3 { dst, a, b } => {
            format!("Instr.mul3 ⟨{dst}, by decide⟩ ⟨{a}, by decide⟩ ⟨{b}, by decide⟩")
        }
        Op::Dot3 { dst, a, b } => {
            format!("Instr.dot3 ⟨{dst}, by decide⟩ ⟨{a}, by decide⟩ ⟨{b}, by decide⟩")
        }
        Op::Sum3 { dst, src } => {
            format!("Instr.sum3 ⟨{dst}, by decide⟩ ⟨{src}, by decide⟩")
        }
        Op::Br3 { neg, zero, pos } => {
            format!("Instr.br3 ⟨{neg}, by decide⟩ ⟨{zero}, by decide⟩ ⟨{pos}, by decide⟩")
        }
        Op::Jmp { target } => format!("Instr.jmp ⟨{target}, by decide⟩"),
        Op::Halt => "Instr.halt".to_string(),
    }
}

fn program_expr(program: &[Op]) -> String {
    let items: Vec<String> = program.iter().map(|&op| instr_expr(op)).collect();
    format!("[{}]", items.join(", "))
}

fn word_lanes() -> ([Trit; LANES], [Trit; LANES]) {
    let w = std::array::from_fn(|i| match (i * 7 + 2) % 3 {
        0 => Trit::Neg,
        1 => Trit::Zero,
        _ => Trit::Pos,
    });
    let v = std::array::from_fn(|i| match (i * 11 + 1) % 3 {
        0 => Trit::Zero,
        1 => Trit::Pos,
        _ => Trit::Neg,
    });
    (w, v)
}

fn trit_list_expr(lanes: &[Trit; LANES]) -> String {
    let items: Vec<&str> = lanes.iter().map(|&t| trit_expr(t)).collect();
    format!("[{}]", items.join(", "))
}

fn run(
    program: &[Op],
    mems: &[(usize, TritWord)],
    fuel: u64,
) -> (Result<RunReport, Fault>, Machine) {
    let mut machine = Machine::new();
    for &(addr, value) in mems {
        machine.set_mem(addr, value);
    }
    let report = machine.run(program, fuel);
    (report, machine)
}

fn main() {
    let all_ops = vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Load { dst: 1, addr: 1 },
        Op::Store { src: 1, addr: 2 },
        Op::Splat {
            dst: 2,
            value: Trit::Pos,
        },
        Op::Neg { dst: 3, src: 0 },
        Op::And { dst: 4, a: 0, b: 1 },
        Op::Or { dst: 5, a: 0, b: 1 },
        Op::Xor { dst: 6, a: 0, b: 1 },
        Op::Add3 { dst: 7, a: 0, b: 1 },
        Op::Mul3 { dst: 8, a: 0, b: 1 },
        Op::Dot3 { dst: 2, a: 0, b: 1 },
        Op::Sum3 { dst: 3, src: 0 },
        Op::Br3 {
            neg: 0,
            zero: 0,
            pos: 0,
        },
        Op::Jmp { target: 0 },
        Op::Halt,
    ];
    let dot_program = vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Load { dst: 1, addr: 1 },
        Op::Dot3 { dst: 2, a: 0, b: 1 },
        Op::Halt,
    ];
    let sum_program = vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Sum3 { dst: 1, src: 0 },
        Op::Halt,
    ];
    let alu_program = vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Load { dst: 1, addr: 1 },
        Op::Add3 { dst: 2, a: 0, b: 1 },
        Op::Mul3 { dst: 3, a: 0, b: 1 },
        Op::Sum3 { dst: 4, src: 2 },
        Op::Dot3 { dst: 5, a: 0, b: 1 },
        Op::Halt,
    ];
    let logic_program = vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Load { dst: 1, addr: 1 },
        Op::Neg { dst: 2, src: 0 },
        Op::And { dst: 3, a: 0, b: 1 },
        Op::Or { dst: 4, a: 0, b: 1 },
        Op::Xor { dst: 5, a: 0, b: 1 },
        Op::Store { src: 5, addr: 2 },
        Op::Halt,
    ];
    let branch_program = vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Sum3 { dst: 0, src: 0 },
        Op::Br3 {
            neg: 3,
            zero: 5,
            pos: 7,
        },
        Op::Splat {
            dst: 1,
            value: Trit::Pos,
        },
        Op::Halt,
        Op::Splat {
            dst: 1,
            value: Trit::Zero,
        },
        Op::Halt,
        Op::Splat {
            dst: 1,
            value: Trit::Neg,
        },
        Op::Halt,
    ];
    let loop_program = vec![Op::Jmp { target: 0 }];
    let programs: Vec<Vec<Op>> = vec![
        all_ops,
        dot_program.clone(),
        sum_program.clone(),
        alu_program.clone(),
        logic_program.clone(),
        branch_program.clone(),
        loop_program,
    ];
    let encoded: Vec<Vec<u8>> = programs
        .iter()
        .map(|p| {
            let bytes = encode(p).expect("golden program must encode");
            assert_eq!(decode(&bytes).expect("golden bytes must decode"), *p);
            bytes
        })
        .collect();

    let (w_lanes, v_lanes) = word_lanes();
    let w = TritWord::from_slice(&w_lanes);
    let v = TritWord::from_slice(&v_lanes);
    let (dot_report, _) = run(&dot_program, &[(0, w), (1, v)], 4);
    let dot_report = dot_report.expect("dot program halts");
    let (sum_report, _) = run(&sum_program, &[(0, w), (1, v)], 3);
    let sum_report = sum_report.expect("sum program halts");
    let (alu_report, alu_machine) = run(&alu_program, &[(0, w), (1, v)], 7);
    let alu_report = alu_report.expect("alu program halts");
    let (logic_report, logic_machine) = run(&logic_program, &[(0, w), (1, v)], 8);
    let logic_report = logic_report.expect("logic program halts");

    let branch_word = |pos_count: usize| {
        let mut lanes = [Trit::Zero; LANES];
        for slot in lanes.iter_mut().take(pos_count) {
            *slot = Trit::Pos;
        }
        TritWord::from_slice(&lanes)
    };
    let branch_neg_word = branch_word(2);
    let branch_zero_word = branch_word(0);
    let branch_pos_word = branch_word(1);
    let branch_cases = [
        (branch_neg_word, Trit::Neg),
        (branch_zero_word, Trit::Zero),
        (branch_pos_word, Trit::Pos),
    ];
    let mut branch_results: Vec<(Trit, RunReport, Trit)> = Vec::new();
    for (word, expected_flag) in branch_cases {
        let (report, machine) = run(&branch_program, &[(0, word)], 8);
        let report = report.expect("branch program halts");
        assert_eq!(report.flag, expected_flag);
        branch_results.push((expected_flag, report, machine.reg(1).get(0)));
    }
    assert_eq!(
        Machine::new().run(&[Op::Jmp { target: 0 }], 3),
        Err(Fault::StepLimit)
    );
    let oob = Machine::new().run(&[Op::Jmp { target: 9 }], 2);
    assert_eq!(oob, Err(Fault::PcOutOfBounds));

    let mut out = String::new();
    out.push_str(
        "/-\nTritFormal / NativeVectors.lean\n\n**自动生成**：由 `crates/trit-machines/examples/native_vectors.rs`\n产出，并由 `scripts/native_lean_align.py` 逐字核对；不要手改。\n-/\n\nimport TritFormal.NativeCodec\n\nnamespace TritFormal.NativeVectors\n\nopen TritFormal.NativeMachine\nopen TritFormal.NativeCodec\n\nset_option maxRecDepth 20000\n\ndef wordOf (xs : List Trit) : Word 81 := fun i => xs.getD i.val .zero\n\ndef emptyState : State 81 :=\n  { regs := fun _ => fun _ => .zero\n  , mem := fun _ => fun _ => .zero\n  , pc := 0, flag := .zero, steps := 0, status := .running }\n\ndef goldenPrograms : List (List Instr) :=\n  [ ",
    );
    for (i, program) in programs.iter().enumerate() {
        if i > 0 {
            out.push_str("\n  , ");
        }
        out.push_str(&program_expr(program));
    }
    out.push_str("\n  ]\n\ndef goldenBytes : List (List Nat) :=\n  [ ");
    for (i, bytes) in encoded.iter().enumerate() {
        if i > 0 {
            out.push_str("\n  , ");
        }
        let items: Vec<String> = bytes.iter().map(|b| b.to_string()).collect();
        out.push_str(&format!("[{}]", items.join(", ")));
    }
    out.push_str("\n  ]\n\n");
    out.push_str("theorem encode_vectors_agree :\n    goldenPrograms.map encodeProg = goldenBytes := by decide\n\n");
    out.push_str(
        "theorem decode_vectors_agree :\n    goldenPrograms.map (fun p => decode (encodeProg p)) = goldenPrograms.map some := by\n  decide\n\n",
    );
    out.push_str(&format!(
        "def inputWList : List Trit := {}\n\ndef inputVList : List Trit := {}\n\ndef inputW : Word 81 := wordOf inputWList\n\ndef inputV : Word 81 := wordOf inputVList\n\n",
        trit_list_expr(&w_lanes),
        trit_list_expr(&v_lanes)
    ));

    out.push_str(&format!(
        "theorem runtime_dot_agree :\n    let s := run dotProgram 4 (initDot inputW inputV)\n    s.status = .halted ∧ s.steps = 4 ∧ s.flag = {} := by decide\n\n",
        trit_expr(dot_report.flag)
    ));
    out.push_str(&format!(
        "theorem runtime_sum_agree :\n    let s := run sumProgram 3 (initDot inputW inputV)\n    s.status = .halted ∧ s.steps = 3 ∧ s.flag = {} := by decide\n\n",
        trit_expr(sum_report.flag)
    ));
    out.push_str(&format!(
        "theorem runtime_alu_agree :\n    let s := run aluProgram 7 (initDot inputW inputV)\n    s.status = .halted ∧ s.steps = 7 ∧ s.flag = {} ∧\n      s.regs ⟨2, by decide⟩ ⟨0, by decide⟩ = {} ∧\n      s.regs ⟨3, by decide⟩ ⟨0, by decide⟩ = {} ∧\n      s.regs ⟨4, by decide⟩ ⟨0, by decide⟩ = {} ∧\n      s.regs ⟨5, by decide⟩ ⟨0, by decide⟩ = {} := by decide\n\n",
        trit_expr(alu_report.flag),
        trit_expr(alu_machine.reg(2).get(0)),
        trit_expr(alu_machine.reg(3).get(0)),
        trit_expr(alu_machine.reg(4).get(0)),
        trit_expr(alu_machine.reg(5).get(0)),
    ));
    out.push_str(&format!(
        "theorem runtime_logic_agree :\n    let s := run logicProgram 8 (initDot inputW inputV)\n    s.status = .halted ∧ s.steps = 8 ∧ s.flag = {} ∧\n      s.regs ⟨2, by decide⟩ ⟨0, by decide⟩ = {} ∧\n      s.regs ⟨3, by decide⟩ ⟨0, by decide⟩ = {} ∧\n      s.regs ⟨4, by decide⟩ ⟨0, by decide⟩ = {} ∧\n      s.regs ⟨5, by decide⟩ ⟨0, by decide⟩ = {} ∧\n      s.mem ⟨2, by decide⟩ ⟨0, by decide⟩ = {} := by decide\n\n",
        trit_expr(logic_report.flag),
        trit_expr(logic_machine.reg(2).get(0)),
        trit_expr(logic_machine.reg(3).get(0)),
        trit_expr(logic_machine.reg(4).get(0)),
        trit_expr(logic_machine.reg(5).get(0)),
        trit_expr(logic_machine.mem(2).get(0)),
    ));

    out.push_str(&format!(
        "def branchTestProgram : List Instr := {}\n\ndef branchNegWord : Word 81 := wordOf [.pos, .pos]\n\ndef branchZeroWord : Word 81 := wordOf []\n\ndef branchPosWord : Word 81 := wordOf [.pos]\n\ndef branchInit (m : Word 81) : State 81 :=\n  {{ emptyState with mem := fun i => if i = 0 then m else fun _ => .zero }}\n\n",
        program_expr(&branch_program)
    ));
    let mut branch_clauses: Vec<String> = Vec::new();
    for (idx, (_, report, reg)) in branch_results.iter().enumerate() {
        let word = ["branchNegWord", "branchZeroWord", "branchPosWord"][idx];
        let status = if report.halted { "halted" } else { "running" };
        branch_clauses.push(format!(
            "    (let s := run branchTestProgram 8 (branchInit {word})\n     s.status = .{status} ∧ s.steps = {} ∧ s.flag = {} ∧ s.regs ⟨1, by decide⟩ ⟨0, by decide⟩ = {})",
            report.steps,
            trit_expr(report.flag),
            trit_expr(*reg),
        ));
    }
    out.push_str("theorem runtime_branch_agree :\n");
    out.push_str(&branch_clauses.join(" ∧\n"));
    out.push_str(" := by decide\n\n");

    out.push_str(
        "theorem runtime_loop_limit_agree :\n    let s := run loopProgram 3 emptyState\n    s.status = .faulted .stepLimit ∧ s.steps = 3 ∧ s.pc = 0 := by decide\n\n",
    );
    out.push_str(
        "theorem runtime_pc_oob_agree :\n    let s := run [Instr.jmp ⟨9, by decide⟩] 2 emptyState\n    s.status = .faulted .pcOutOfBounds ∧ s.steps = 1 := by decide\n\n",
    );
    out.push_str("end TritFormal.NativeVectors\n");
    print!("{out}");
}
