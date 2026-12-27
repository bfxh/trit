//! Human-readable NTVM-1 assembly text.
//!
//! The syntax is one instruction per line; `#` starts a comment and labels end
//! with `:`. Labels resolve to instruction indices. Register operands are
//! `r0..r8`, memory operands are `[0]..[242]`, splat values are `N` / `Z` / `P`
//! (also `-1` / `0` / `+1`), and branch targets are instruction indices or
//! labels. Disassembly always emits the canonical numeric form so that
//! `assemble(&disassemble(&ops)) == Ok(ops)` for every well-formed program.

use std::collections::BTreeMap;
use std::fmt::{self, Write};

use super::asm::{MAX_INSNS, Op};
use super::word::{MEM_WORDS, REGS, Trit};

/// Assembly text error with a 1-based source line number.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TextError {
    /// 1-based line number where the error was found.
    pub line: usize,
    /// Human-readable reason.
    pub message: String,
}

impl TextError {
    fn at(line: usize, message: impl Into<String>) -> Self {
        Self {
            line,
            message: message.into(),
        }
    }
}

impl fmt::Display for TextError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        if self.line == 0 {
            write!(f, "{}", self.message)
        } else {
            write!(f, "第 {} 行：{}", self.line, self.message)
        }
    }
}

impl std::error::Error for TextError {}

#[derive(Debug, Clone)]
enum Target {
    Num(u8),
    Label(String),
}

enum Pending {
    Ready(Op),
    Br3(Target, Target, Target),
    Jmp(Target),
}

struct PendingLine {
    line: usize,
    op: Pending,
}

fn valid_label(name: &str) -> bool {
    let mut chars = name.chars();
    matches!(chars.next(), Some(c) if c.is_ascii_alphabetic() || c == '_')
        && chars.all(|c| c.is_ascii_alphanumeric() || c == '_')
}

fn parse_decimal(tok: &str, line: usize, what: &str) -> Result<usize, TextError> {
    if tok.is_empty() || !tok.bytes().all(|b| b.is_ascii_digit()) {
        return Err(TextError::at(line, format!("{what}不是非负整数：{tok}")));
    }
    tok.parse()
        .map_err(|_| TextError::at(line, format!("{what}太大：{tok}")))
}

fn parse_reg(tok: &str, line: usize) -> Result<u8, TextError> {
    let digits = tok
        .strip_prefix('r')
        .or_else(|| tok.strip_prefix('R'))
        .ok_or_else(|| TextError::at(line, format!("寄存器应写成 r0..r8：{tok}")))?;
    if digits.is_empty() || !digits.bytes().all(|b| b.is_ascii_digit()) {
        return Err(TextError::at(line, format!("寄存器应写成 r0..r8：{tok}")));
    }
    let value: usize = digits
        .parse()
        .map_err(|_| TextError::at(line, format!("寄存器超出范围：{tok}")))?;
    if value >= REGS {
        return Err(TextError::at(
            line,
            format!("寄存器超出范围（0..{}）：{tok}", REGS - 1),
        ));
    }
    Ok(value as u8)
}

fn parse_addr(tok: &str, line: usize) -> Result<u8, TextError> {
    let inner = tok
        .strip_prefix('[')
        .and_then(|rest| rest.strip_suffix(']'))
        .ok_or_else(|| TextError::at(line, format!("内存地址应写成 [0]..[242]：{tok}")))?;
    let value = parse_decimal(inner, line, "内存地址")?;
    if value >= MEM_WORDS {
        return Err(TextError::at(
            line,
            format!("内存地址超出范围（0..{}）：{tok}", MEM_WORDS - 1),
        ));
    }
    Ok(value as u8)
}

fn parse_target(tok: &str, line: usize) -> Result<Target, TextError> {
    if tok.bytes().all(|b| b.is_ascii_digit()) && !tok.is_empty() {
        let value = parse_decimal(tok, line, "跳转目标")?;
        if value >= MAX_INSNS {
            return Err(TextError::at(
                line,
                format!("跳转目标超出范围（0..{}）：{tok}", MAX_INSNS - 1),
            ));
        }
        return Ok(Target::Num(value as u8));
    }
    if !valid_label(tok) {
        return Err(TextError::at(line, format!("非法跳转目标：{tok}")));
    }
    Ok(Target::Label(tok.to_string()))
}

fn parse_trit(tok: &str, line: usize) -> Result<Trit, TextError> {
    match tok.to_ascii_uppercase().as_str() {
        "N" | "-1" | "NEG" => Ok(Trit::Neg),
        "Z" | "0" | "ZERO" => Ok(Trit::Zero),
        "P" | "1" | "+1" | "POS" => Ok(Trit::Pos),
        _ => Err(TextError::at(
            line,
            format!("三值常量应为 N/Z/P（或 -1/0/+1）：{tok}"),
        )),
    }
}

fn expect_args<'a>(
    args: &'a [&str],
    count: usize,
    line: usize,
    mnemonic: &str,
) -> Result<&'a [&'a str], TextError> {
    if args.len() != count {
        return Err(TextError::at(
            line,
            format!("{mnemonic} 需要 {count} 个操作数，实际收到 {}", args.len()),
        ));
    }
    Ok(args)
}

fn parse_instruction(mnemonic: &str, args: &[&str], line: usize) -> Result<Pending, TextError> {
    let pending = match mnemonic {
        "LOAD" => {
            let args = expect_args(args, 2, line, mnemonic)?;
            Pending::Ready(Op::Load {
                dst: parse_reg(args[0], line)?,
                addr: parse_addr(args[1], line)?,
            })
        }
        "STORE" => {
            let args = expect_args(args, 2, line, mnemonic)?;
            Pending::Ready(Op::Store {
                src: parse_reg(args[0], line)?,
                addr: parse_addr(args[1], line)?,
            })
        }
        "SPLAT" => {
            let args = expect_args(args, 2, line, mnemonic)?;
            Pending::Ready(Op::Splat {
                dst: parse_reg(args[0], line)?,
                value: parse_trit(args[1], line)?,
            })
        }
        "NEG" => {
            let args = expect_args(args, 2, line, mnemonic)?;
            Pending::Ready(Op::Neg {
                dst: parse_reg(args[0], line)?,
                src: parse_reg(args[1], line)?,
            })
        }
        "AND" | "OR" | "XOR" | "ADD3" | "MUL3" | "DOT3" => {
            let args = expect_args(args, 3, line, mnemonic)?;
            let dst = parse_reg(args[0], line)?;
            let a = parse_reg(args[1], line)?;
            let b = parse_reg(args[2], line)?;
            Pending::Ready(match mnemonic {
                "AND" => Op::And { dst, a, b },
                "OR" => Op::Or { dst, a, b },
                "XOR" => Op::Xor { dst, a, b },
                "ADD3" => Op::Add3 { dst, a, b },
                "MUL3" => Op::Mul3 { dst, a, b },
                _ => Op::Dot3 { dst, a, b },
            })
        }
        "SUM3" => {
            let args = expect_args(args, 2, line, mnemonic)?;
            Pending::Ready(Op::Sum3 {
                dst: parse_reg(args[0], line)?,
                src: parse_reg(args[1], line)?,
            })
        }
        "BR3" => {
            let args = expect_args(args, 3, line, mnemonic)?;
            Pending::Br3(
                parse_target(args[0], line)?,
                parse_target(args[1], line)?,
                parse_target(args[2], line)?,
            )
        }
        "JMP" => {
            let args = expect_args(args, 1, line, mnemonic)?;
            Pending::Jmp(parse_target(args[0], line)?)
        }
        "HALT" => {
            expect_args(args, 0, line, mnemonic)?;
            Pending::Ready(Op::Halt)
        }
        _ => return Err(TextError::at(line, format!("未知指令：{mnemonic}"))),
    };
    Ok(pending)
}

fn resolve_target(
    target: &Target,
    line: usize,
    labels: &BTreeMap<String, usize>,
) -> Result<u8, TextError> {
    match target {
        Target::Num(value) => Ok(*value),
        Target::Label(name) => {
            let value = labels
                .get(name)
                .copied()
                .ok_or_else(|| TextError::at(line, format!("未定义标签：{name}")))?;
            if value >= MAX_INSNS {
                return Err(TextError::at(
                    line,
                    format!("标签 {name} 指向超出编码范围的指令下标 {value}"),
                ));
            }
            Ok(value as u8)
        }
    }
}

/// Assemble NTVM-1 text into instructions.
///
/// Parsing checks syntax and operand encodability (`r0..r8`, address
/// `0..242`, target `0..242`, at most 243 instructions). Out-of-program branch
/// targets remain legal at assembly time, matching wire decoding; execution
/// reports [`super::machine::Fault`] when such a target is actually taken.
pub fn assemble(source: &str) -> Result<Vec<Op>, TextError> {
    let mut labels: BTreeMap<String, usize> = BTreeMap::new();
    let mut pending: Vec<PendingLine> = Vec::new();
    for (index, raw) in source.lines().enumerate() {
        let line = index + 1;
        let code = raw.split('#').next().unwrap_or("").trim();
        if code.is_empty() {
            continue;
        }
        let mut rest = code;
        while let Some(colon) = rest.find(':') {
            let head = &rest[..colon];
            if head.trim().is_empty() || head.chars().any(char::is_whitespace) {
                break;
            }
            let name = head.trim();
            if !valid_label(name) {
                return Err(TextError::at(line, format!("非法标签名：{name}")));
            }
            if labels.insert(name.to_string(), pending.len()).is_some() {
                return Err(TextError::at(line, format!("重复标签：{name}")));
            }
            rest = rest[colon + 1..].trim_start();
        }
        if rest.is_empty() {
            continue;
        }
        if pending.len() >= MAX_INSNS {
            return Err(TextError::at(line, format!("指令数超过上限 {MAX_INSNS}")));
        }
        let mut parts = rest.splitn(2, char::is_whitespace);
        let mnemonic = parts.next().unwrap_or("").to_ascii_uppercase();
        let arg_text = parts.next().unwrap_or("").replace(',', " ");
        let args: Vec<&str> = arg_text.split_whitespace().collect();
        let op = parse_instruction(&mnemonic, &args, line)?;
        pending.push(PendingLine { line, op });
    }
    let mut ops = Vec::with_capacity(pending.len());
    for entry in pending {
        let op = match entry.op {
            Pending::Ready(op) => op,
            Pending::Br3(neg, zero, pos) => Op::Br3 {
                neg: resolve_target(&neg, entry.line, &labels)?,
                zero: resolve_target(&zero, entry.line, &labels)?,
                pos: resolve_target(&pos, entry.line, &labels)?,
            },
            Pending::Jmp(target) => Op::Jmp {
                target: resolve_target(&target, entry.line, &labels)?,
            },
        };
        ops.push(op);
    }
    Ok(ops)
}

fn trit_name(value: Trit) -> char {
    match value {
        Trit::Neg => 'N',
        Trit::Zero => 'Z',
        Trit::Pos => 'P',
    }
}

/// Render instructions as canonical NTVM-1 assembly text.
pub fn disassemble(ops: &[Op]) -> String {
    let mut out = String::new();
    for op in ops {
        let result = match *op {
            Op::Load { dst, addr } => writeln!(out, "LOAD r{dst}, [{addr}]"),
            Op::Store { src, addr } => writeln!(out, "STORE r{src}, [{addr}]"),
            Op::Splat { dst, value } => {
                writeln!(out, "SPLAT r{dst}, {}", trit_name(value))
            }
            Op::Neg { dst, src } => writeln!(out, "NEG r{dst}, r{src}"),
            Op::And { dst, a, b } => writeln!(out, "AND r{dst}, r{a}, r{b}"),
            Op::Or { dst, a, b } => writeln!(out, "OR r{dst}, r{a}, r{b}"),
            Op::Xor { dst, a, b } => writeln!(out, "XOR r{dst}, r{a}, r{b}"),
            Op::Add3 { dst, a, b } => writeln!(out, "ADD3 r{dst}, r{a}, r{b}"),
            Op::Mul3 { dst, a, b } => writeln!(out, "MUL3 r{dst}, r{a}, r{b}"),
            Op::Dot3 { dst, a, b } => writeln!(out, "DOT3 r{dst}, r{a}, r{b}"),
            Op::Sum3 { dst, src } => writeln!(out, "SUM3 r{dst}, r{src}"),
            Op::Br3 { neg, zero, pos } => writeln!(out, "BR3 {neg}, {zero}, {pos}"),
            Op::Jmp { target } => writeln!(out, "JMP {target}"),
            Op::Halt => writeln!(out, "HALT"),
        };
        debug_assert!(result.is_ok());
    }
    out
}
