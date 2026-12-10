//! 最小 `.tspec` 文本格式：解析、展开、全枚举复核。
//!
//! 语法只有三条：
//! ```text
//! algebra k3|l3|b3
//! circuit name(a, b, c) -> t { t = expr }
//! assert equiv name(a, b, c) = expr
//! ```
//! 电路体只允许一条赋值；`assert` 的实参必须是变量名，按形参同时替换
//! 到电路体和期望表达式，再用 [`crate::enumerate`] 做 `3^n` 全枚举。
//! 变量数超过 [`MAX_ENUM_VARS`] 直接报错，不做抽样。

use std::collections::BTreeMap;
use std::fmt;

use trit_core::algebra::Algebra;
use trit_core::ast::{Expr, is_identifier, is_reserved_token};
use trit_core::parser::{ParseError, Parser};

use crate::enumerate::{self, Counterexample, MAX_ENUM_VARS};
use crate::{Ir, IrError};

/// 一次成功复核的摘要。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Report {
    /// 电路名。
    pub circuit: String,
    /// 使用的代数。
    pub algebra: Algebra,
    /// 输入个数。
    pub inputs: usize,
    /// 实际枚举的赋值个数（`3^变量数`）。
    pub assignments: usize,
}

impl fmt::Display for Report {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "{} ({:?}): {} inputs, {} assignments -> OK",
            self.circuit, self.algebra, self.inputs, self.assignments
        )
    }
}
/// `.tspec` 解析或复核失败。
#[derive(Debug, thiserror::Error)]
pub enum SpecError {
    /// 行级语法错误。
    #[error("第 {line} 行：{detail}")]
    Syntax {
        /// 行号（从 1 开始）。
        line: usize,
        /// 说明。
        detail: String,
    },
    /// 表达式解析失败。
    #[error("第 {line} 行：表达式解析失败：{source}")]
    Parse {
        /// 行号。
        line: usize,
        /// 底层解析错误。
        #[source]
        source: ParseError,
    },
    /// 表达式无法构造成 IR。
    #[error("第 {line} 行：无法构造 IR：{source}")]
    Build {
        /// 行号。
        line: usize,
        /// 底层 IR 错误。
        #[source]
        source: IrError,
    },
    /// `assert` 引用了未定义的电路。
    #[error("第 {line} 行：未知电路 `{name}`")]
    UnknownCircuit {
        /// 行号。
        line: usize,
        /// 电路名。
        name: String,
    },
    /// 实参个数与形参不一致。
    #[error("第 {line} 行：参数个数 {got}，电路 `{circuit}` 需要 {expected}")]
    ArgCount {
        /// 行号。
        line: usize,
        /// 电路名。
        circuit: String,
        /// 形参个数。
        expected: usize,
        /// 实参个数。
        got: usize,
    },
    /// 枚举复核自身失败。
    #[error("第 {line} 行：枚举复核失败：{detail}")]
    Enum {
        /// 行号。
        line: usize,
        /// 说明。
        detail: String,
    },
    /// 变量数超过上限。
    #[error("第 {line} 行：变量数 {vars} 超过枚举上限 {limit}")]
    TooManyVars {
        /// 行号。
        line: usize,
        /// 变量数。
        vars: usize,
        /// 上限。
        limit: usize,
    },
    /// 断言不成立。
    #[error("第 {line} 行：断言不成立，首条反例 {witness:?}")]
    NotEquivalent {
        /// 行号。
        line: usize,
        /// 反例。
        witness: Counterexample,
    },
}

/// 解析 `.tspec` 并做全枚举复核。
pub fn check(text: &str) -> Result<Report, SpecError> {
    let spec = Spec::parse(text)?;
    let circuit = &spec.circuit;
    if spec.assertion.name != circuit.name {
        return Err(SpecError::UnknownCircuit {
            line: spec.assertion.line,
            name: spec.assertion.name.clone(),
        });
    }
    let args = if spec.assertion.args.is_empty() {
        circuit.inputs.clone()
    } else {
        spec.assertion.args.clone()
    };
    if args.len() != circuit.inputs.len() {
        return Err(SpecError::ArgCount {
            line: spec.assertion.line,
            circuit: circuit.name.clone(),
            expected: circuit.inputs.len(),
            got: args.len(),
        });
    }

    let mut map = BTreeMap::new();
    for (formal, actual) in circuit.inputs.iter().zip(&args) {
        if !is_identifier(actual) || is_reserved_token(actual) {
            return Err(SpecError::Syntax {
                line: spec.assertion.line,
                detail: format!("实参 `{actual}` 不是合法变量名"),
            });
        }
        map.insert(formal.clone(), actual.clone());
    }

    let body = substitute(&circuit.body, &map);
    let expected = substitute(&spec.assertion.expected, &map);
    let before = Ir::from_expr(&body).map_err(|source| SpecError::Build {
        line: circuit.body_line,
        source,
    })?;
    let after = Ir::from_expr(&expected).map_err(|source| SpecError::Build {
        line: spec.assertion.line,
        source,
    })?;

    let mut vars = before.variables();
    vars.extend(after.variables());
    vars.extend(args.iter().cloned());
    vars.sort();
    vars.dedup();
    if vars.len() > MAX_ENUM_VARS {
        return Err(SpecError::TooManyVars {
            line: spec.assertion.line,
            vars: vars.len(),
            limit: MAX_ENUM_VARS,
        });
    }
    let assignments = 3usize.pow(vars.len() as u32);

    match enumerate::equivalent(&before, &after, &vars, spec.algebra) {
        Ok(None) => Ok(Report {
            circuit: circuit.name.clone(),
            algebra: spec.algebra,
            inputs: circuit.inputs.len(),
            assignments,
        }),
        Ok(Some(witness)) => Err(SpecError::NotEquivalent {
            line: spec.assertion.line,
            witness,
        }),
        Err(err) => Err(SpecError::Enum {
            line: spec.assertion.line,
            detail: err.to_string(),
        }),
    }
}

struct Spec {
    algebra: Algebra,
    circuit: Circuit,
    assertion: Assertion,
}

struct Circuit {
    name: String,
    inputs: Vec<String>,
    body: Expr,
    body_line: usize,
}

struct Assertion {
    name: String,
    args: Vec<String>,
    expected: Expr,
    line: usize,
}

impl Spec {
    fn parse(text: &str) -> Result<Self, SpecError> {
        let mut algebra = Algebra::Kleene;
        let mut circuit = None;
        let mut assertion = None;
        let mut lines = text.lines().enumerate();

        while let Some((index, raw)) = lines.next() {
            let line_no = index + 1;
            let line = strip_comment(raw);
            if line.is_empty() {
                continue;
            }
            if let Some(rest) = line.strip_prefix("algebra ") {
                algebra = Algebra::parse(rest).ok_or_else(|| SpecError::Syntax {
                    line: line_no,
                    detail: format!("未知代数 `{rest}`"),
                })?;
                continue;
            }
            if let Some(rest) = line.strip_prefix("circuit ") {
                if circuit.is_some() {
                    return Err(SpecError::Syntax {
                        line: line_no,
                        detail: "只支持一个 circuit".to_string(),
                    });
                }
                let (name, inputs, output) = parse_header(rest, line_no)?;
                let (body_line, body_text) = parse_body(&mut lines, line_no)?;
                let (lhs, rhs) = body_text.split_once('=').ok_or_else(|| SpecError::Syntax {
                    line: body_line,
                    detail: "电路体需要 `名字 = 表达式`".to_string(),
                })?;
                if lhs.trim() != output {
                    return Err(SpecError::Syntax {
                        line: body_line,
                        detail: format!("电路体必须赋给输出 `{output}`"),
                    });
                }
                let body = parse_expr(rhs, body_line)?;
                circuit = Some(Circuit {
                    name,
                    inputs,
                    body,
                    body_line,
                });
                continue;
            }
            if let Some(rest) = line.strip_prefix("assert ") {
                if assertion.is_some() {
                    return Err(SpecError::Syntax {
                        line: line_no,
                        detail: "只支持一个 assert".to_string(),
                    });
                }
                let rest = rest
                    .strip_prefix("equiv ")
                    .ok_or_else(|| SpecError::Syntax {
                        line: line_no,
                        detail: "只支持 `assert equiv`".to_string(),
                    })?;
                let (lhs, rhs) = rest.split_once('=').ok_or_else(|| SpecError::Syntax {
                    line: line_no,
                    detail: "assert 需要 `=`".to_string(),
                })?;
                let (name, args) = parse_call(lhs.trim(), line_no)?;
                let expected = parse_expr(rhs, line_no)?;
                assertion = Some(Assertion {
                    name,
                    args,
                    expected,
                    line: line_no,
                });
                continue;
            }
            return Err(SpecError::Syntax {
                line: line_no,
                detail: format!("无法识别的行 `{line}`"),
            });
        }

        let circuit = circuit.ok_or_else(|| SpecError::Syntax {
            line: 1,
            detail: "缺少 circuit".to_string(),
        })?;
        let assertion = assertion.ok_or_else(|| SpecError::Syntax {
            line: 1,
            detail: "缺少 assert equiv".to_string(),
        })?;

        Ok(Self {
            algebra,
            circuit,
            assertion,
        })
    }
}

fn strip_comment(raw: &str) -> &str {
    let line = raw.split('#').next().unwrap_or("");
    line.trim()
}

fn parse_header(rest: &str, line: usize) -> Result<(String, Vec<String>, String), SpecError> {
    let open = rest.find('(').ok_or_else(|| SpecError::Syntax {
        line,
        detail: "circuit 头缺少 `(`".to_string(),
    })?;
    let close = rest.find(')').ok_or_else(|| SpecError::Syntax {
        line,
        detail: "circuit 头缺少 `)`".to_string(),
    })?;
    if close <= open {
        return Err(SpecError::Syntax {
            line,
            detail: "circuit 头的括号顺序不对".to_string(),
        });
    }
    let name = rest[..open].trim();
    if !is_identifier(name) {
        return Err(SpecError::Syntax {
            line,
            detail: format!("电路名 `{name}` 不合法"),
        });
    }
    let inputs = split_names(&rest[open + 1..close], line)?;
    if inputs.is_empty() {
        return Err(SpecError::Syntax {
            line,
            detail: "电路至少需要一个输入".to_string(),
        });
    }
    let tail = rest[close + 1..].trim();
    let tail = tail.strip_prefix("->").ok_or_else(|| SpecError::Syntax {
        line,
        detail: "circuit 头缺少 `->`".to_string(),
    })?;
    let output = tail
        .split_whitespace()
        .next()
        .ok_or_else(|| SpecError::Syntax {
            line,
            detail: "circuit 头缺少输出名".to_string(),
        })?;
    if !is_identifier(output) {
        return Err(SpecError::Syntax {
            line,
            detail: format!("输出名 `{output}` 不合法"),
        });
    }
    if is_reserved_token(output) {
        return Err(SpecError::Syntax {
            line,
            detail: format!("输出名 `{output}` 是保留常量"),
        });
    }
    if !tail.contains('{') {
        return Err(SpecError::Syntax {
            line,
            detail: "circuit 头需要以 `{` 结尾".to_string(),
        });
    }
    Ok((name.to_string(), inputs, output.to_string()))
}

fn split_names(text: &str, line: usize) -> Result<Vec<String>, SpecError> {
    let mut names = Vec::new();
    for raw in text.split(',') {
        let name = raw.trim();
        if name.is_empty() {
            return Err(SpecError::Syntax {
                line,
                detail: "参数列表里有空名字".to_string(),
            });
        }
        if !is_identifier(name) {
            return Err(SpecError::Syntax {
                line,
                detail: format!("变量名 `{name}` 不合法"),
            });
        }
        if is_reserved_token(name) {
            return Err(SpecError::Syntax {
                line,
                detail: format!("变量名 `{name}` 是保留常量"),
            });
        }
        if names.contains(&name.to_string()) {
            return Err(SpecError::Syntax {
                line,
                detail: format!("变量名 `{name}` 重复"),
            });
        }
        names.push(name.to_string());
    }
    Ok(names)
}

fn parse_body<'a>(
    lines: &mut impl Iterator<Item = (usize, &'a str)>,
    header_line: usize,
) -> Result<(usize, &'a str), SpecError> {
    let mut body = None;
    for (index, raw) in lines {
        let line_no = index + 1;
        let line = strip_comment(raw);
        if line.is_empty() {
            continue;
        }
        if line == "}" {
            return body.ok_or_else(|| SpecError::Syntax {
                line: header_line,
                detail: "电路体是空的".to_string(),
            });
        }
        if body.is_some() {
            return Err(SpecError::Syntax {
                line: line_no,
                detail: "电路体只支持一条赋值".to_string(),
            });
        }
        body = Some((line_no, line));
    }
    Err(SpecError::Syntax {
        line: header_line,
        detail: "电路体缺少 `}`".to_string(),
    })
}

fn parse_call(text: &str, line: usize) -> Result<(String, Vec<String>), SpecError> {
    if let Some(open) = text.find('(') {
        let close = text.find(')').ok_or_else(|| SpecError::Syntax {
            line,
            detail: "调用缺少 `)`".to_string(),
        })?;
        if close <= open || !text[close + 1..].trim().is_empty() {
            return Err(SpecError::Syntax {
                line,
                detail: "调用括号后还有多余内容".to_string(),
            });
        }
        let name = text[..open].trim();
        if !is_identifier(name) {
            return Err(SpecError::Syntax {
                line,
                detail: format!("电路名 `{name}` 不合法"),
            });
        }
        let args = split_names(&text[open + 1..close], line)?;
        Ok((name.to_string(), args))
    } else {
        let name = text.trim();
        if !is_identifier(name) {
            return Err(SpecError::Syntax {
                line,
                detail: format!("电路名 `{name}` 不合法"),
            });
        }
        Ok((name.to_string(), Vec::new()))
    }
}

fn parse_expr(text: &str, line: usize) -> Result<Expr, SpecError> {
    Parser::parse(text).map_err(|source| SpecError::Parse { line, source })
}

fn substitute(expr: &Expr, map: &BTreeMap<String, String>) -> Expr {
    match expr {
        Expr::Const(value) => Expr::Const(*value),
        Expr::Var(name) => Expr::Var(map.get(name).cloned().unwrap_or_else(|| name.clone())),
        Expr::Not(inner) => Expr::Not(Box::new(substitute(inner, map))),
        Expr::And(left, right) => Expr::And(
            Box::new(substitute(left, map)),
            Box::new(substitute(right, map)),
        ),
        Expr::Or(left, right) => Expr::Or(
            Box::new(substitute(left, map)),
            Box::new(substitute(right, map)),
        ),
        Expr::Xor(left, right) => Expr::Xor(
            Box::new(substitute(left, map)),
            Box::new(substitute(right, map)),
        ),
        Expr::Implies(left, right) => Expr::Implies(
            Box::new(substitute(left, map)),
            Box::new(substitute(right, map)),
        ),
        Expr::Equiv(left, right) => Expr::Equiv(
            Box::new(substitute(left, map)),
            Box::new(substitute(right, map)),
        ),
    }
}
