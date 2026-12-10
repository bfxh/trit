//! IR 证书：把有序 arena 的节点表、根与真值表指纹写成一份可复核的文本。
//!
//! 证书不写“我算过了”，只写**能被第三方重算的输入**：变量表、每个节点的算子与子节点
//! 下标、根下标，以及 `3^n` 个赋值上的结果串。复核只做三件事：按文件重建 DAG、校验
//! arena 不变量（子节点下标小于本节点、根是最后一个），再用
//! [`crate::enumerate::truth_table`] 重算一遍并逐位比对；任何一位不符即判红。
//!
//! 文本是行式的，顺序固定，便于入库与 diff：
//!
//! ```text
//! # trit-ir-cert 1
//! algebra k3
//! vars a b c
//! nodes 5
//! 0 var a
//! 1 var b
//! 2 and 0 1
//! 3 var c
//! 4 or 2 3
//! root 4
//! truth 000102120...
//! ```
//!
//! 节点行只有 `const 0|1|2`、`var <名字>`、`not <i>`、`and|or|xor|implies|equiv <i> <j>`；
//! 真值串一位一赋值（`0` 假 / `1` 未知 / `2` 真），顺序与
//! [`crate::enumerate`] 的赋值序一致（变量表低位起，`rest % 3`）。

use std::fmt;

use trit_core::algebra::Algebra;
use trit_core::value::Ternary;

use crate::enumerate::{MAX_ENUM_VARS, truth_table};
use crate::{Ir, Node, NodeId, Op};

/// 证书头：格式名 + 版本号。改格式就换版本，旧的检查器必须拒读。
pub const HEADER: &str = "# trit-ir-cert 1";

/// 一次成功复核的摘要。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Report {
    /// 使用的代数。
    pub algebra: Algebra,
    /// 变量表（字典序，去重）。
    pub vars: Vec<String>,
    /// 节点数。
    pub nodes: usize,
    /// 根下标（等于 `nodes - 1`）。
    pub root: NodeId,
    /// 实际重算的赋值个数（`3^变量数`）。
    pub assignments: usize,
}

impl fmt::Display for Report {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "{}: {} vars, {} nodes, root {}, {} assignments -> OK",
            short_name(self.algebra),
            self.vars.len(),
            self.nodes,
            self.root,
            self.assignments
        )
    }
}

/// 证书生成或复核失败。
#[derive(Debug, thiserror::Error)]
pub enum CertError {
    /// 行级语法错误。
    #[error("第 {line} 行：{detail}")]
    Syntax {
        /// 行号（从 1 开始）。
        line: usize,
        /// 说明。
        detail: String,
    },
    /// 代数名不认识。
    #[error("第 {line} 行：未知代数 `{name}`（可选 k3 / l3 / b3）")]
    Algebra {
        /// 行号。
        line: usize,
        /// 原文。
        name: String,
    },
    /// 变量数超过枚举上限。
    #[error("变量数 {vars} 超过枚举上限 {limit}（3^{vars} 个赋值；证书不抽样）")]
    TooManyVars {
        /// 实际变量数。
        vars: usize,
        /// 上限。
        limit: usize,
    },
    /// 变量表与 DAG 里出现的变量对不上。
    #[error("变量表与 IR 不符：声明 {declared:?}，DAG 实际 {actual:?}")]
    Vars {
        /// 文件声明的变量表。
        declared: Vec<String>,
        /// DAG 里真实出现的变量。
        actual: Vec<String>,
    },
    /// 节点行非法。
    #[error("第 {line} 行：节点 {index} 非法：{detail}")]
    Node {
        /// 行号。
        line: usize,
        /// 节点下标。
        index: usize,
        /// 说明。
        detail: String,
    },
    /// 根下标不是最后一个节点。
    #[error("根下标应为 {expected}（最后一个节点），实际 {got}")]
    Root {
        /// 期望值。
        expected: NodeId,
        /// 文件写的值。
        got: NodeId,
    },
    /// 真值串长度与变量数不匹配。
    #[error("真值串长度应为 3^{vars} = {expected}，实际 {got}")]
    TruthLen {
        /// 变量数。
        vars: usize,
        /// 期望长度。
        expected: usize,
        /// 实际长度。
        got: usize,
    },
    /// 真值串某一位与重算结果不符。
    #[error("真值串第 {index} 位：证书写 {claimed:?}，重算得 {actual:?}")]
    Mismatch {
        /// 第几位（从 0 开始，按枚举序）。
        index: usize,
        /// 证书里的值。
        claimed: Ternary,
        /// 重算得到的值。
        actual: Ternary,
    },
    /// IR 构造失败（结构与 arena 不变量被破坏）。
    #[error("无法构造 IR：{0}")]
    Build(#[from] crate::IrError),
}

/// 把 IR 渲染成证书文本（变量表取 [`Ir::variables`]）。
pub fn render(ir: &Ir, alg: Algebra) -> Result<String, CertError> {
    let vars = ir.variables();
    if vars.len() > MAX_ENUM_VARS {
        return Err(CertError::TooManyVars {
            vars: vars.len(),
            limit: MAX_ENUM_VARS,
        });
    }
    let table = truth_table(ir, &vars, alg).map_err(|_| CertError::TooManyVars {
        vars: vars.len(),
        limit: MAX_ENUM_VARS,
    })?;
    let mut out = String::new();
    out.push_str(HEADER);
    out.push('\n');
    out.push_str("algebra ");
    out.push_str(short_name(alg));
    out.push('\n');
    out.push_str("vars");
    for name in &vars {
        out.push(' ');
        out.push_str(name);
    }
    out.push('\n');
    out.push_str(&format!("nodes {}\n", ir.node_count()));
    for (index, node) in ir.nodes().iter().enumerate() {
        out.push_str(&format!("{index} "));
        out.push_str(&node_text(node));
        out.push('\n');
    }
    out.push_str(&format!("root {}\n", ir.root()));
    out.push_str("truth ");
    for value in &table {
        out.push(digit(*value));
    }
    out.push('\n');
    Ok(out)
}

/// 复核一份证书文本：重建 DAG、重算 `3^n` 真值表并逐位比对。
pub fn check(text: &str) -> Result<Report, CertError> {
    let mut parser = Lines::new(text);
    let header = parser.next_line()?.unwrap_or_default();
    if header.trim() != HEADER {
        return Err(parser.syntax(1, format!("缺少证书头 `{HEADER}`")));
    }
    let (alg_line, alg_text) = parser.field("algebra")?;
    let Some(alg) = Algebra::parse(&alg_text) else {
        return Err(CertError::Algebra {
            line: alg_line,
            name: alg_text,
        });
    };
    let (vars_line, vars_text) = parser.field("vars")?;
    let vars = split_vars(&vars_text, vars_line)?;
    if vars.len() > MAX_ENUM_VARS {
        return Err(CertError::TooManyVars {
            vars: vars.len(),
            limit: MAX_ENUM_VARS,
        });
    }
    let (_, count_text) = parser.field("nodes")?;
    let count: usize = count_text
        .parse()
        .map_err(|_| parser.syntax(parser.line_no(), "nodes 后面要一个整数"))?;
    let mut nodes = Vec::with_capacity(count);
    for index in 0..count {
        let (line, body) = parser.node_line(index)?;
        nodes.push(parse_node(index, &body, line)?);
    }
    let (_, root_text) = parser.field("root")?;
    let root: NodeId = root_text
        .parse()
        .map_err(|_| parser.syntax(parser.line_no(), "root 后面要一个整数"))?;
    let (truth_line, truth_text) = parser.field("truth")?;
    if let Some(extra) = parser.next_line()?
        && !extra.trim().is_empty()
    {
        return Err(parser.syntax(parser.line_no(), "truth 之后还有多余内容"));
    }
    let expected = nodes.len().saturating_sub(1);
    if root != expected {
        return Err(CertError::Root {
            expected,
            got: root,
        });
    }
    let ir = Ir::from_parts(nodes, root);
    let actual_vars = ir.variables();
    if actual_vars != vars {
        return Err(CertError::Vars {
            declared: vars,
            actual: actual_vars,
        });
    }
    let total = 3usize.pow(vars.len() as u32);
    if truth_text.len() != total {
        return Err(CertError::TruthLen {
            vars: vars.len(),
            expected: total,
            got: truth_text.len(),
        });
    }
    let table = truth_table(&ir, &vars, alg).map_err(|_| CertError::TooManyVars {
        vars: vars.len(),
        limit: MAX_ENUM_VARS,
    })?;
    for (index, value) in table.iter().enumerate() {
        let claimed = truth_text
            .as_bytes()
            .get(index)
            .and_then(|byte| parse_digit(*byte as char))
            .ok_or_else(|| CertError::Syntax {
                line: truth_line,
                detail: format!("真值串第 {index} 位不是 0/1/2"),
            })?;
        if claimed != *value {
            return Err(CertError::Mismatch {
                index,
                claimed,
                actual: *value,
            });
        }
    }
    Ok(Report {
        algebra: alg,
        vars,
        nodes: ir.node_count(),
        root,
        assignments: total,
    })
}

fn split_vars(text: &str, line: usize) -> Result<Vec<String>, CertError> {
    let mut vars: Vec<String> = text.split_whitespace().map(str::to_string).collect();
    let mut sorted = vars.clone();
    sorted.sort();
    sorted.dedup();
    if sorted != vars {
        vars.sort();
        vars.dedup();
        return Err(CertError::Syntax {
            line,
            detail: format!("变量表必须字典序且不重复，应为 {:?}", vars),
        });
    }
    Ok(vars)
}

fn parse_node(index: usize, body: &str, line: usize) -> Result<Node, CertError> {
    let tokens: Vec<&str> = body.split_whitespace().collect();
    let Some(op) = tokens.first() else {
        return Err(CertError::Node {
            line,
            index,
            detail: "空节点行".into(),
        });
    };
    let child = |position: usize| -> Result<NodeId, CertError> {
        let raw = tokens.get(position).ok_or_else(|| CertError::Node {
            line,
            index,
            detail: format!("`{op}` 缺少第 {position} 个子节点下标"),
        })?;
        let id: NodeId = raw.parse().map_err(|_| CertError::Node {
            line,
            index,
            detail: format!("子节点下标 `{raw}` 不是整数"),
        })?;
        if id >= index {
            return Err(CertError::Node {
                line,
                index,
                detail: format!("子节点下标 {id} 不小于本节点 {index}（arena 必须后序）"),
            });
        }
        Ok(id)
    };
    let node = match *op {
        "const" => {
            let raw = tokens.get(1).ok_or_else(|| CertError::Node {
                line,
                index,
                detail: "`const` 缺少取值".into(),
            })?;
            let value = parse_digit_text(raw).ok_or_else(|| CertError::Node {
                line,
                index,
                detail: format!("常量取值 `{raw}` 不是 0/1/2"),
            })?;
            Node::Const(value)
        }
        "var" => {
            let raw = tokens.get(1).ok_or_else(|| CertError::Node {
                line,
                index,
                detail: "`var` 缺少名字".into(),
            })?;
            Node::Var((*raw).to_string())
        }
        "not" => Node::Unary(Op::Not, child(1)?),
        "and" | "or" | "xor" | "implies" | "equiv" => {
            let op = match *op {
                "and" => Op::And,
                "or" => Op::Or,
                "xor" => Op::Xor,
                "implies" => Op::Implies,
                _ => Op::Equiv,
            };
            Node::Binary(op, child(1)?, child(2)?)
        }
        other => {
            return Err(CertError::Node {
                line,
                index,
                detail: format!("未知算子 `{other}`"),
            });
        }
    };
    Ok(node)
}

fn node_text(node: &Node) -> String {
    match node {
        Node::Const(value) => format!("const {}", digit(*value)),
        Node::Var(name) => format!("var {name}"),
        Node::Unary(_, a) => format!("not {a}"),
        Node::Binary(op, a, b) => format!("{} {a} {b}", op_text(*op)),
    }
}

fn op_text(op: Op) -> &'static str {
    match op {
        Op::Not => "not",
        Op::And => "and",
        Op::Or => "or",
        Op::Xor => "xor",
        Op::Implies => "implies",
        Op::Equiv => "equiv",
    }
}

/// 代数的短名（与 `.tspec` 一致）。
fn short_name(alg: Algebra) -> &'static str {
    match alg {
        Algebra::Kleene => "k3",
        Algebra::Lukasiewicz => "l3",
        Algebra::Bochvar => "b3",
    }
}

fn digit(value: Ternary) -> char {
    match value {
        Ternary::False => '0',
        Ternary::Unknown => '1',
        Ternary::True => '2',
    }
}

fn parse_digit(byte: char) -> Option<Ternary> {
    match byte {
        '0' => Some(Ternary::False),
        '1' => Some(Ternary::Unknown),
        '2' => Some(Ternary::True),
        _ => None,
    }
}

fn parse_digit_text(text: &str) -> Option<Ternary> {
    let mut chars = text.chars();
    let first = chars.next()?;
    if chars.next().is_some() {
        return None;
    }
    parse_digit(first)
}

/// 行游标：带行号的取行，错误里给的是人看的位置。
struct Lines<'a> {
    lines: std::str::Lines<'a>,
    line: usize,
}

impl<'a> Lines<'a> {
    fn new(text: &'a str) -> Self {
        Self {
            lines: text.lines(),
            line: 0,
        }
    }

    fn line_no(&self) -> usize {
        self.line.max(1)
    }

    fn next_line(&mut self) -> Result<Option<&'a str>, CertError> {
        for line in self.lines.by_ref() {
            self.line += 1;
            if !line.trim().is_empty() {
                return Ok(Some(line));
            }
        }
        Ok(None)
    }

    fn syntax(&self, line: usize, detail: impl Into<String>) -> CertError {
        CertError::Syntax {
            line,
            detail: detail.into(),
        }
    }

    fn field(&mut self, name: &str) -> Result<(usize, String), CertError> {
        let line = self
            .next_line()?
            .ok_or_else(|| self.syntax(self.line_no(), format!("缺少 `{name}` 行")))?;
        let number = self.line;
        let rest = line
            .trim()
            .strip_prefix(name)
            .ok_or_else(|| self.syntax(number, format!("这一行应为 `{name}`")))?;
        if !rest.is_empty() && !rest.starts_with(' ') {
            return Err(self.syntax(number, format!("这一行应为 `{name}`")));
        }
        Ok((number, rest.trim().to_string()))
    }

    fn node_line(&mut self, index: usize) -> Result<(usize, String), CertError> {
        let line = self
            .next_line()?
            .ok_or_else(|| self.syntax(self.line_no(), format!("缺少节点 {index}")))?;
        let number = self.line;
        let rest = line
            .trim()
            .strip_prefix(&index.to_string())
            .ok_or_else(|| self.syntax(number, format!("这一行应为节点 {index}")))?;
        let body = rest.trim_start().to_string();
        if body.is_empty() || rest.starts_with(|c: char| c.is_alphanumeric()) {
            return Err(self.syntax(number, format!("节点 {index} 的算子缺失")));
        }
        Ok((number, body))
    }
}
