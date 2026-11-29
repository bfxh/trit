//! Thompson 展开：指令数 + AST 嵌套深度双预算，避免 `{1}` 链递归爆栈。

use super::{Ast, Instr, MAX_DEPTH, MAX_PROG};

pub(super) fn emit(ast: &Ast, prog: &mut Vec<Instr>) -> Result<(), String> {
    emit_at(ast, prog, 0)
}

fn emit_at(ast: &Ast, prog: &mut Vec<Instr>, depth: usize) -> Result<(), String> {
    if depth > MAX_DEPTH {
        return Err(format!("AST 嵌套超过上限（{MAX_DEPTH}）"));
    }
    if prog.len() > MAX_PROG {
        return Err(format!("NFA 超预算（{MAX_PROG} 指令）"));
    }
    match ast {
        Ast::Byte(bs) => prog.push(Instr::Byte(bs.clone())),
        Ast::Assert(k) => prog.push(Instr::Assert(*k)),
        Ast::Concat(items) => {
            for it in items {
                emit_at(it, prog, depth + 1)?;
            }
        }
        Ast::Alt(branches) => {
            // 链式 Split：branch1 → Jmp(end) → branch2 → …（分支序 = 优先序）
            let mut jumps = Vec::new();
            for (i, b) in branches.iter().enumerate() {
                if i + 1 < branches.len() {
                    let split_at = prog.len();
                    prog.push(Instr::Split(0, 0));
                    let branch_start = prog.len();
                    emit_at(b, prog, depth + 1)?;
                    jumps.push(prog.len());
                    prog.push(Instr::Jmp(0));
                    let next = prog.len();
                    prog[split_at] = Instr::Split(branch_start, next);
                } else {
                    emit_at(b, prog, depth + 1)?;
                }
            }
            let end = prog.len();
            for j in jumps {
                prog[j] = Instr::Jmp(end);
            }
        }
        Ast::Repeat {
            node,
            min,
            max,
            greedy,
        } => emit_repeat(node, *min, *max, *greedy, prog, depth + 1)?,
    }
    Ok(())
}

/// 重复展开：无上界 = Split 循环；有上界 = min 副本 + (max-min) 个可选。
fn emit_repeat(
    node: &Ast,
    min: u32,
    max: Option<u32>,
    greedy: bool,
    prog: &mut Vec<Instr>,
    depth: usize,
) -> Result<(), String> {
    if min > 255 || max.is_some_and(|m| m.saturating_sub(min) > 255) {
        // 展开爆炸闸：副本数上界 255（超过如实不支持，不静默截断）
        return Err("量词副本数超上限（255）".into());
    }
    match max {
        None => {
            // min 个必选副本 + 无界星环
            for _ in 0..min {
                emit_at(node, prog, depth)?;
            }
            let l1 = prog.len();
            prog.push(Instr::Split(0, 0));
            let body = prog.len();
            emit_at(node, prog, depth)?;
            prog.push(Instr::Jmp(l1));
            let exit = prog.len();
            prog[l1] = if greedy {
                Instr::Split(body, exit)
            } else {
                Instr::Split(exit, body)
            };
        }
        Some(m) => {
            for _ in 0..min {
                emit_at(node, prog, depth)?;
            }
            let mut splits = Vec::new();
            for _ in min..m {
                let split_at = prog.len();
                prog.push(Instr::Split(0, 0));
                splits.push(split_at);
                let body = prog.len();
                emit_at(node, prog, depth)?;
                prog[split_at] = if greedy {
                    Instr::Split(body, 0)
                } else {
                    Instr::Split(0, body)
                };
            }
            let end = prog.len();
            for s in splits {
                prog[s] = match &prog[s] {
                    Instr::Split(body, 0) if greedy => Instr::Split(*body, end),
                    Instr::Split(0, body) => Instr::Split(end, *body),
                    other => other.clone(),
                };
            }
        }
    }
    Ok(())
}
