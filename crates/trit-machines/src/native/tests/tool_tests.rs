use crate::native::asm::{MAX_INSNS, Op, encode};
use crate::native::text::{TextError, assemble, disassemble};
use crate::native::word::Trit;

fn every_instruction() -> Vec<Op> {
    vec![
        Op::Load { dst: 8, addr: 242 },
        Op::Store { src: 0, addr: 0 },
        Op::Splat {
            dst: 3,
            value: Trit::Zero,
        },
        Op::Neg { dst: 8, src: 0 },
        Op::And { dst: 1, a: 2, b: 8 },
        Op::Or { dst: 2, a: 3, b: 7 },
        Op::Xor { dst: 4, a: 5, b: 6 },
        Op::Add3 { dst: 5, a: 8, b: 1 },
        Op::Mul3 { dst: 6, a: 0, b: 4 },
        Op::Dot3 { dst: 7, a: 1, b: 2 },
        Op::Sum3 { dst: 0, src: 8 },
        Op::Br3 {
            neg: 242,
            zero: 0,
            pos: 14,
        },
        Op::Jmp { target: 242 },
        Op::Halt,
    ]
}

#[test]
fn native_text_roundtrips_every_instruction() {
    let ops = every_instruction();
    let text = disassemble(&ops);
    assert!(text.ends_with('\n'));
    let parsed = assemble(&text).expect("disassembly must reassemble");
    assert_eq!(parsed, ops);
    assert_eq!(encode(&parsed), encode(&ops));
}

#[test]
fn native_text_resolves_labels_and_aliases() {
    let source = "\
# loop body
start: LOAD r0, [0]
        SPLAT r1, -1
        SUM3 r2, r0
        BR3 done, start, 1 # inline comment
done:   HALT
";
    let ops = assemble(source).expect("valid assembly");
    assert_eq!(
        ops,
        vec![
            Op::Load { dst: 0, addr: 0 },
            Op::Splat {
                dst: 1,
                value: Trit::Neg,
            },
            Op::Sum3 { dst: 2, src: 0 },
            Op::Br3 {
                neg: 4,
                zero: 0,
                pos: 1,
            },
            Op::Halt,
        ]
    );
}

#[test]
fn native_text_accepts_all_splat_spellings() {
    let source = "\
SPLAT r0, n
SPLAT r1, 0
SPLAT r2, P
SPLAT r3, +1
SPLAT r4, zero
SPLAT r5, pos
";
    let ops = assemble(source).unwrap();
    let values: Vec<Trit> = ops
        .iter()
        .map(|op| match *op {
            Op::Splat { value, .. } => value,
            _ => panic!("expected SPLAT"),
        })
        .collect();
    assert_eq!(
        values,
        vec![
            Trit::Neg,
            Trit::Zero,
            Trit::Pos,
            Trit::Pos,
            Trit::Zero,
            Trit::Pos,
        ]
    );
}

#[test]
fn native_text_reports_line_errors() {
    let err = assemble("LOAD r0, [0]\n\nBR3 missing, 0, 1\nHALT\n").unwrap_err();
    assert_eq!(err.line, 3);
    assert!(err.message.contains("未定义标签"), "{err}");
    let duplicate = assemble("x: HALT\nx: HALT\n").unwrap_err();
    assert_eq!(duplicate.line, 2);
    assert!(duplicate.message.contains("重复标签"), "{duplicate}");
}

#[test]
fn native_text_rejects_bad_operands_and_overflow() {
    let cases = [
        ("LOAD r9, [0]\n", 1, "寄存器"),
        ("LOAD r0, [243]\n", 1, "内存地址"),
        ("JMP 243\n", 1, "跳转目标"),
        ("SUM3 r0\n", 1, "操作数"),
        ("WAT r0\n", 1, "未知指令"),
        ("SPLAT r0, 2\n", 1, "三值常量"),
    ];
    for (source, line, needle) in cases {
        let err: TextError = assemble(source).unwrap_err();
        assert_eq!(err.line, line, "{err}");
        assert!(err.message.contains(needle), "{err}");
    }
    let mut too_many = String::new();
    for _ in 0..=MAX_INSNS {
        too_many.push_str("HALT\n");
    }
    let err = assemble(&too_many).unwrap_err();
    assert_eq!(err.line, MAX_INSNS + 1);
    assert!(err.message.contains("上限"), "{err}");
}

#[test]
fn native_text_matches_checked_in_examples() {
    let dot = include_str!("../../../examples/native/dot3.tvm");
    let ops = assemble(dot).unwrap();
    assert_eq!(
        ops,
        vec![
            Op::Load { dst: 0, addr: 0 },
            Op::Load { dst: 1, addr: 1 },
            Op::Dot3 { dst: 2, a: 0, b: 1 },
            Op::Halt,
        ]
    );
    let branch = include_str!("../../../examples/native/br3.tvm");
    let parsed = assemble(branch).unwrap();
    assert_eq!(
        disassemble(&parsed),
        disassemble(&assemble(&disassemble(&parsed)).unwrap())
    );
    let looped = assemble(include_str!("../../../examples/native/loop_fuel.tvm")).unwrap();
    assert!(matches!(looped.first(), Some(Op::Jmp { target: 0 })));
    let k3 = assemble(include_str!("../../../examples/native/k3_demo.tvm")).unwrap();
    assert!(k3.iter().any(|op| matches!(op, Op::Xor { .. })));
}
