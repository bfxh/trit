//! 最小 `.tspec` 文本格式：解析、实例化与全枚举复核。
//!
//! 语法只有三条：
//! ```text
//! algebra k3|l3|b3
//! circuit name(a, b, c) -> t { t = expr }
//! assert equiv name(a, b, c) = expr
//! ```
//! 电路体只允许一条赋值；`assert` 的实参必须是变量名，按形参同时替换到
//! 电路体和期望表达式，再用 [`crate::enumerate`] 做 `3^n` 全枚举。变量数超过
//! `MAX_ENUM_VARS` 直接报错，不做抽样。

use std::fmt;

use trit_core::algebra::Algebra;

use crate::IrError;
use crate::enumerate::{self, Counterexample};

mod lower;

pub(crate) use lower::{Lowered, lower};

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
        source: trit_core::parser::ParseError,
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
    let lowered = lower(text)?;
    let assignments = lowered.assignments;
    match enumerate::equivalent(
        &lowered.before,
        &lowered.after,
        &lowered.vars,
        lowered.algebra,
    ) {
        Ok(None) => Ok(Report {
            circuit: lowered.name,
            algebra: lowered.algebra,
            inputs: lowered.inputs,
            assignments,
        }),
        Ok(Some(witness)) => Err(SpecError::NotEquivalent {
            line: lowered.assert_line,
            witness,
        }),
        Err(err) => Err(SpecError::Enum {
            line: lowered.assert_line,
            detail: err.to_string(),
        }),
    }
}
