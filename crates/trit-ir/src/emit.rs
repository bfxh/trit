//! 从 `.tspec` 生成 C 片段与 Lean 定理，并在生成时做往返复核。
//!
//! 两个目标都按「前缀全括号」打印：每个算子写成 `f(a, b)`（C）或
//! `f (a) (b)`（Lean），没有优先级问题。生成时立刻把产物正文读回来、
//! 重建成 IR，再和规格做一次全枚举比对——**产物与规格不等价就生成失败**，
//! 不会落出一个没人核对过的文件。
//!
//! 证书覆盖的是「打印出来的表达式与规格同函数」，不覆盖 C 编译器或 Lean
//! 内核本身；这两层要另跑（见 `examples/tspec_emit.rs` 的 `--check`）。

use std::fmt::Write as _;

use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::Assignment;

use crate::enumerate;
use crate::spec::{self, Lowered, SpecError};
use crate::{Ir, Op};

/// 产物目标。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Target {
    /// C 片段（前缀调用式）。
    C,
    /// Lean 定理（前缀调用式 + `by decide`）。
    Lean,
}

/// 一份已通过往返复核的产物。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Artifact {
    /// 目标。
    pub target: Target,
    /// 完整文本。
    pub text: String,
    /// 往返重建后的节点数。
    pub nodes: usize,
    /// 文本字节数。
    pub bytes: usize,
}

/// 一次生成的全部产物。
#[derive(Clone, Debug)]
pub struct Bundle {
    /// C 片段。
    pub c: Artifact,
    /// Lean 定理。
    pub lean: Artifact,
    /// 规格在全部赋值上的取值，`0`/`1`/`2` 依次表示假、未知、真。
    pub truth: String,
}

/// 生成或复核失败。
#[derive(Debug, thiserror::Error)]
pub enum EmitError {
    /// 规格本身不通过。
    #[error("{0}")]
    Spec(#[from] SpecError),
    /// 产物正文读不回来或与规格不等价。
    #[error("{target:?} 产物往返复核失败：{detail}")]
    RoundTrip {
        /// 目标。
        target: Target,
        /// 说明。
        detail: String,
    },
}

/// 生成两个目标并做往返复核；规格自身不成立（`assert` 有反例）时直接失败。
pub fn build(spec_text: &str) -> Result<Bundle, EmitError> {
    spec::check(spec_text)?;
    let lowered = spec::lower(spec_text)?;
    let c = verify(&lowered, Target::C, render_c(&lowered))?;
    let lean = verify(&lowered, Target::Lean, render_lean(&lowered))?;
    Ok(Bundle {
        c,
        lean,
        truth: truth_digits(&lowered),
    })
}

/// 复核一份已有文本（例如提交进仓库的产物）是否仍与规格同函数。
pub fn check_artifact(spec_text: &str, target: Target, text: &str) -> Result<Artifact, EmitError> {
    let lowered = spec::lower(spec_text)?;
    verify(&lowered, target, text.to_string())
}

fn verify(lowered: &Lowered, target: Target, text: String) -> Result<Artifact, EmitError> {
    let body = body_of(&text, target).map_err(|detail| EmitError::RoundTrip { target, detail })?;
    let dialect = dialect(target);
    let expr = Reader::new(&body, dialect)
        .parse_all()
        .map_err(|detail| EmitError::RoundTrip { target, detail })?;
    let rebuilt = Ir::from_expr(&expr).map_err(|err| EmitError::RoundTrip {
        target,
        detail: format!("重建 IR 失败：{err}"),
    })?;
    let mut vars = lowered.vars.clone();
    vars.extend(rebuilt.variables());
    vars.sort();
    vars.dedup();
    match enumerate::equivalent(&rebuilt, &lowered.before, &vars, lowered.algebra) {
        Ok(None) => {}
        Ok(Some(witness)) => {
            return Err(EmitError::RoundTrip {
                target,
                detail: format!("首条反例 {witness:?}"),
            });
        }
        Err(err) => {
            return Err(EmitError::RoundTrip {
                target,
                detail: err.to_string(),
            });
        }
    }
    Ok(Artifact {
        target,
        bytes: text.len(),
        nodes: rebuilt.node_count(),
        text,
    })
}

fn body_of(text: &str, target: Target) -> Result<String, String> {
    let mut lines = text
        .lines()
        .skip_while(|line| !line.contains("trit-body-begin"));
    if lines.next().is_none() {
        return Err("找不到 trit-body-begin".to_string());
    }
    let body: Vec<&str> = lines
        .take_while(|line| !line.contains("trit-body-end"))
        .collect();
    if body.is_empty() {
        return Err("找不到 trit-body-end".to_string());
    }
    let joined = body.join(" ").trim().to_string();
    match target {
        Target::C => joined
            .strip_prefix("return")
            .and_then(|rest| rest.strip_suffix(';'))
            .map(|rest| rest.trim().to_string())
            .ok_or_else(|| "C 正文需要 `return ...;`".to_string()),
        Target::Lean => Ok(joined),
    }
}

struct Dialect {
    comma: bool,
    not: &'static str,
    and: &'static str,
    or: &'static str,
    xor: &'static str,
    implies: &'static str,
    equiv: &'static str,
    consts: [&'static str; 3],
}

static C_DIALECT: Dialect = Dialect {
    comma: true,
    not: "t_not",
    and: "t_and",
    or: "t_or",
    xor: "t_xor",
    implies: "t_implies",
    equiv: "t_equiv",
    consts: ["TRIT_NEG", "TRIT_UNK", "TRIT_POS"],
};

static LEAN_DIALECT: Dialect = Dialect {
    comma: false,
    not: "Trit.not",
    and: "Trit.and",
    or: "Trit.or",
    xor: "Trit.xor",
    implies: "Trit.implies",
    equiv: "Trit.equiv",
    consts: ["Trit.neg", "Trit.unk", "Trit.pos"],
};

fn dialect(target: Target) -> &'static Dialect {
    match target {
        Target::C => &C_DIALECT,
        Target::Lean => &LEAN_DIALECT,
    }
}

impl Dialect {
    fn op(&self, name: &str) -> Option<Op> {
        let op = if name == self.not {
            Op::Not
        } else if name == self.and {
            Op::And
        } else if name == self.or {
            Op::Or
        } else if name == self.xor {
            Op::Xor
        } else if name == self.implies {
            Op::Implies
        } else if name == self.equiv {
            Op::Equiv
        } else {
            return None;
        };
        Some(op)
    }

    fn const_of(&self, name: &str) -> Option<Ternary> {
        let index = self.consts.iter().position(|text| *text == name)?;
        Some([Ternary::False, Ternary::Unknown, Ternary::True][index])
    }

    fn name_of(&self, op: Op) -> &'static str {
        match op {
            Op::Not => self.not,
            Op::And => self.and,
            Op::Or => self.or,
            Op::Xor => self.xor,
            Op::Implies => self.implies,
            Op::Equiv => self.equiv,
        }
    }
}

fn render(expr: &Expr, d: &Dialect, out: &mut String) {
    match expr {
        Expr::Const(value) => out.push_str(d.consts[value.index()]),
        Expr::Var(name) => out.push_str(name),
        Expr::Not(inner) => {
            let mut a = String::new();
            render(inner, d, &mut a);
            if d.comma {
                let _ = write!(out, "{}({a})", d.not);
            } else {
                let _ = write!(out, "{} ({a})", d.not);
            }
        }
        Expr::And(a, b) => binary(Op::And, a, b, d, out),
        Expr::Or(a, b) => binary(Op::Or, a, b, d, out),
        Expr::Xor(a, b) => binary(Op::Xor, a, b, d, out),
        Expr::Implies(a, b) => binary(Op::Implies, a, b, d, out),
        Expr::Equiv(a, b) => binary(Op::Equiv, a, b, d, out),
    }
}

fn binary(op: Op, left: &Expr, right: &Expr, d: &Dialect, out: &mut String) {
    let mut a = String::new();
    let mut b = String::new();
    render(left, d, &mut a);
    render(right, d, &mut b);
    let f = d.name_of(op);
    if d.comma {
        let _ = write!(out, "{f}({a}, {b})");
    } else {
        let _ = write!(out, "{f} ({a}) ({b})");
    }
}

fn truth_digits(lowered: &Lowered) -> String {
    let vars = &lowered.vars;
    let total = 3usize.pow(vars.len() as u32);
    let mut out = String::with_capacity(total);
    for code in 0..total {
        let mut rest = code;
        let mut assignment = Assignment::new();
        for var in vars {
            let value = [Ternary::False, Ternary::Unknown, Ternary::True][rest % 3];
            rest /= 3;
            assignment.set(var.clone(), value);
        }
        let value = lowered.before.eval(&assignment, lowered.algebra);
        out.push(char::from_digit(value.index() as u32, 10).unwrap_or('?'));
    }
    out
}

fn render_c(lowered: &Lowered) -> String {
    let d = dialect(Target::C);
    let vars = &lowered.vars;
    let total = 3usize.pow(vars.len() as u32);
    let mut out = String::new();
    let _ = writeln!(
        out,
        "/* {} ({:?})：由 trit-ir 从 .tspec 生成，勿手改。 */",
        lowered.name, lowered.algebra
    );
    let _ = writeln!(out, "/* 三值编码：0 = 假，1 = 未知，2 = 真。 */");
    out.push_str("typedef enum { TRIT_NEG = 0, TRIT_UNK = 1, TRIT_POS = 2 } trit;\n\n");
    let _ = writeln!(out, "static trit t_not(trit a) {{");
    let _ = writeln!(
        out,
        "    static const trit t[3] = {{ {} }};",
        table_row(lowered, Op::Not, Ternary::False)
    );
    out.push_str("    return t[a];\n}\n\n");
    for op in [Op::And, Op::Or, Op::Xor, Op::Implies, Op::Equiv] {
        let f = d.name_of(op);
        let _ = writeln!(out, "static trit {f}(trit a, trit b) {{");
        out.push_str("    static const trit t[3][3] = {\n");
        for row in [Ternary::False, Ternary::Unknown, Ternary::True] {
            let _ = writeln!(out, "        {{ {} }},", table_row(lowered, op, row));
        }
        out.push_str("    };\n    return t[a][b];\n}\n\n");
    }
    let params = if vars.is_empty() {
        "void".to_string()
    } else {
        vars.iter()
            .map(|var| format!("trit {var}"))
            .collect::<Vec<_>>()
            .join(", ")
    };
    let mut body = String::new();
    render(&lowered.body, d, &mut body);
    let _ = writeln!(out, "trit {}({params}) {{", lowered.name);
    out.push_str("    /* trit-body-begin */\n");
    let _ = writeln!(out, "    return {body};");
    out.push_str("    /* trit-body-end */\n}\n\n");
    out.push_str("#ifdef TRIT_SELFTEST\n#include <stdio.h>\n\nint main(void) {\n");
    let _ = writeln!(out, "    for (int i = 0; i < {total}; i++) {{");
    out.push_str("        int rest = i;\n");
    for (index, _) in vars.iter().enumerate() {
        let _ = writeln!(out, "        trit trit_{index} = (trit)(rest % 3);");
        out.push_str("        rest /= 3;\n");
    }
    let args = (0..vars.len())
        .map(|index| format!("trit_{index}"))
        .collect::<Vec<_>>()
        .join(", ");
    let _ = writeln!(
        out,
        "        printf(\"%d\", (int){}({args}));",
        lowered.name
    );
    out.push_str("    }\n    printf(\"\\n\");\n    return 0;\n}\n#endif\n");
    out
}

fn table_row(lowered: &Lowered, op: Op, first: Ternary) -> String {
    let alg = lowered.algebra;
    let second = [Ternary::False, Ternary::Unknown, Ternary::True];
    if op == Op::Not {
        return second
            .iter()
            .map(|value| alg.not(*value).index().to_string())
            .collect::<Vec<_>>()
            .join(", ");
    }
    second
        .iter()
        .map(|b| {
            let value = match op {
                Op::And => alg.and(first, *b),
                Op::Or => alg.or(first, *b),
                Op::Xor => alg.strong_add(first, *b),
                Op::Implies => alg.implies(first, *b),
                Op::Equiv => alg.equiv(first, *b),
                Op::Not => unreachable!(),
            };
            value.index().to_string()
        })
        .collect::<Vec<_>>()
        .join(", ")
}

fn render_lean(lowered: &Lowered) -> String {
    let d = dialect(Target::Lean);
    let mut out = String::new();
    let _ = writeln!(
        out,
        "/- {} ({:?})：由 trit-ir 从 .tspec 生成，勿手改。 -/",
        lowered.name, lowered.algebra
    );
    out.push_str("namespace TritSpec\n\n");
    out.push_str("/- 三值：neg = 假，unk = 未知，pos = 真。 -/\n");
    out.push_str("inductive Trit where\n  | neg\n  | unk\n  | pos\n");
    out.push_str("  deriving DecidableEq, Repr\n\nnamespace Trit\n\n");
    let _ = writeln!(out, "def not : Trit → Trit");
    for a in [Ternary::False, Ternary::Unknown, Ternary::True] {
        let _ = writeln!(
            out,
            "  | .{} => .{}",
            lean_ctor(a),
            lean_ctor(lowered.algebra.not(a))
        );
    }
    for op in [Op::And, Op::Or, Op::Xor, Op::Implies, Op::Equiv] {
        let _ = writeln!(out, "\ndef {} : Trit → Trit → Trit", op_name(op));
        for a in [Ternary::False, Ternary::Unknown, Ternary::True] {
            for b in [Ternary::False, Ternary::Unknown, Ternary::True] {
                let value = match op {
                    Op::And => lowered.algebra.and(a, b),
                    Op::Or => lowered.algebra.or(a, b),
                    Op::Xor => lowered.algebra.strong_add(a, b),
                    Op::Implies => lowered.algebra.implies(a, b),
                    Op::Equiv => lowered.algebra.equiv(a, b),
                    Op::Not => unreachable!(),
                };
                let _ = writeln!(
                    out,
                    "  | .{}, .{} => .{}",
                    lean_ctor(a),
                    lean_ctor(b),
                    lean_ctor(value)
                );
            }
        }
    }
    out.push_str("\nend Trit\n\n");
    let vars = &lowered.vars;
    let binders = if vars.is_empty() {
        String::new()
    } else {
        format!(" ({} : Trit)", vars.join(" "))
    };
    let mut body = String::new();
    render(&lowered.body, d, &mut body);
    let _ = writeln!(out, "/- 电路 {}。 -/", lowered.name);
    let _ = writeln!(out, "def {}{binders} : Trit :=", lowered.name);
    out.push_str("  -- trit-body-begin\n");
    let _ = writeln!(out, "  {body}");
    out.push_str("  -- trit-body-end\n\n");
    let mut expected = String::new();
    render(&lowered.expected, d, &mut expected);
    let quantifier = if vars.is_empty() {
        String::new()
    } else {
        format!("∀ {} : Trit, ", vars.join(" "))
    };
    let call = if vars.is_empty() {
        lowered.name.clone()
    } else {
        format!("{} {}", lowered.name, vars.join(" "))
    };
    let _ = writeln!(
        out,
        "/- 断言：两侧在全部 3^{} 个赋值上一致。 -/",
        vars.len()
    );
    let _ = writeln!(
        out,
        "theorem {}_equiv : {quantifier}{call} = {expected} := by",
        lowered.name
    );
    if vars.is_empty() {
        out.push_str("  decide\n");
    } else {
        let _ = writeln!(out, "  intro {}", vars.join(" "));
        let mut tactic = String::new();
        for var in vars {
            let _ = write!(tactic, "cases {var} <;> ");
        }
        let _ = writeln!(out, "  {tactic}decide");
    }
    out.push_str("\nend TritSpec\n");
    out
}

fn lean_ctor(value: Ternary) -> &'static str {
    match value {
        Ternary::False => "neg",
        Ternary::Unknown => "unk",
        Ternary::True => "pos",
    }
}

fn op_name(op: Op) -> &'static str {
    match op {
        Op::Not => "not",
        Op::And => "and",
        Op::Or => "or",
        Op::Xor => "xor",
        Op::Implies => "implies",
        Op::Equiv => "equiv",
    }
}

struct Reader<'a> {
    chars: Vec<char>,
    pos: usize,
    dialect: &'a Dialect,
}

impl<'a> Reader<'a> {
    fn new(text: &str, dialect: &'a Dialect) -> Self {
        Self {
            chars: text.chars().collect(),
            pos: 0,
            dialect,
        }
    }

    fn parse_all(mut self) -> Result<Expr, String> {
        let expr = self.expr()?;
        self.skip_ws();
        if self.pos != self.chars.len() {
            return Err(format!("正文后还有多余字符（第 {} 个）", self.pos));
        }
        Ok(expr)
    }

    fn skip_ws(&mut self) {
        while self.chars.get(self.pos).is_some_and(|c| c.is_whitespace()) {
            self.pos += 1;
        }
    }

    fn bump(&mut self) -> Option<char> {
        self.skip_ws();
        let c = self.chars.get(self.pos).copied();
        if c.is_some() {
            self.pos += 1;
        }
        c
    }

    fn expect(&mut self, want: char) -> Result<(), String> {
        match self.bump() {
            Some(c) if c == want => Ok(()),
            Some(c) => Err(format!("期望 `{want}`，实际 `{c}`")),
            None => Err(format!("期望 `{want}`，正文结束")),
        }
    }

    fn ident(&mut self) -> Result<String, String> {
        self.skip_ws();
        let start = self.pos;
        while let Some(c) = self.chars.get(self.pos) {
            if c.is_alphanumeric() || *c == '_' || *c == '.' {
                self.pos += 1;
            } else {
                break;
            }
        }
        if start == self.pos {
            return Err("期望名字".to_string());
        }
        Ok(self.chars[start..self.pos].iter().collect())
    }

    fn expr(&mut self) -> Result<Expr, String> {
        let name = self.ident()?;
        if let Some(op) = self.dialect.op(&name) {
            return self.call(op);
        }
        if let Some(value) = self.dialect.const_of(&name) {
            return Ok(Expr::Const(value));
        }
        Ok(Expr::Var(name))
    }

    fn call(&mut self, op: Op) -> Result<Expr, String> {
        self.expect('(')?;
        let first = self.expr()?;
        if op == Op::Not {
            self.expect(')')?;
            return Ok(Expr::Not(Box::new(first)));
        }
        if self.dialect.comma {
            self.expect(',')?;
        } else {
            self.expect(')')?;
            self.expect('(')?;
        }
        let second = self.expr()?;
        self.expect(')')?;
        let (a, b) = (Box::new(first), Box::new(second));
        Ok(match op {
            Op::And => Expr::And(a, b),
            Op::Or => Expr::Or(a, b),
            Op::Xor => Expr::Xor(a, b),
            Op::Implies => Expr::Implies(a, b),
            Op::Equiv => Expr::Equiv(a, b),
            Op::Not => unreachable!(),
        })
    }
}
