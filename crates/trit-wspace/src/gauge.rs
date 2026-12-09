//! 结构级 gauge 规则：解析、可执行检查与事务式应用。
//!
//! 这层规则直接对应 Lean `TritFormal.WSPGaugeDsl.GaugeRule` 的结构语义：
//!
//! - `swap-adjacent k`：第 `k` 层前两行 + 第 `k+1` 层前两列互换；
//! - `swap-adjacent-row k r`：第 `k` 层第 `r`/`r+1` 行 + 第 `k+1` 层第 `r`/`r+1`
//!   列互换；
//! - `negate-row k r`：第 `k` 层第 `r` 行取反 + 第 `k+1` 层第 `r` 列取反；
//! - `set-scale k r v`：只改第 `k` 层第 `r` 行的 f32 scale。
//!
//! 解析只负责把文本变成规则；`check` / `apply` 才做可执行的结构检查。所有编辑
//! 先由 [`GaugeRule::patch`] 拼成一个 [`Patch`]，再走 `Patch::apply` 的
//! “全部校验后再逐条应用”事务语义——检查失败不会留下半改状态。

use std::fmt;
use std::str::FromStr;

use crate::edit::{Edit, Patch};
use crate::error::{Error, Result};
use crate::net::{Layer, Net};

/// 一条结构级 gauge 规则。
#[derive(Clone, Debug, PartialEq)]
pub enum GaugeRule {
    /// 空规则。
    Nop,
    /// 第 `layer` 层前两行 + 下一层前两列互换。
    SwapAdjacent {
        /// 层号。
        layer: usize,
    },
    /// 第 `layer` 层第 `row`/`row+1` 行 + 下一层第 `row`/`row+1` 列互换。
    SwapAdjacentRow {
        /// 层号。
        layer: usize,
        /// 起始行/列号。
        row: usize,
    },
    /// 第 `layer` 层第 `row` 行取反 + 下一层第 `row` 列取反。
    NegateRow {
        /// 层号。
        layer: usize,
        /// 行/列号。
        row: usize,
    },
    /// 改第 `layer` 层第 `row` 行的 scale。
    SetScale {
        /// 层号。
        layer: usize,
        /// 行号。
        row: usize,
        /// 新的有限正 scale。
        value: f32,
    },
}

fn parse_err(msg: impl Into<String>) -> Error {
    Error::Parse {
        line: 1,
        msg: msg.into(),
    }
}

fn parse_usize(text: &str, what: &str) -> Result<usize> {
    text.parse::<usize>()
        .map_err(|_| parse_err(format!("{what} 不是非负整数: `{text}`")))
}

fn next_index(parts: &mut std::str::SplitWhitespace<'_>, what: &str) -> Result<usize> {
    parts
        .next()
        .ok_or_else(|| parse_err(format!("缺少 {what}")))
        .and_then(|text| parse_usize(text, what))
}

fn ensure_done(parts: &mut std::str::SplitWhitespace<'_>) -> Result<()> {
    if parts.next().is_some() {
        return Err(parse_err("规则尾部还有多余参数"));
    }
    Ok(())
}

impl GaugeRule {
    /// 解析单行结构规则；空白分隔，参数不足或多余都报 [`Error::Parse`]。
    pub fn parse(text: &str) -> Result<Self> {
        let mut parts = text.split_whitespace();
        let op = parts.next().ok_or_else(|| parse_err("空规则"))?;
        let rule = match op {
            "nop" => Self::Nop,
            "swap-adjacent" => Self::SwapAdjacent {
                layer: next_index(&mut parts, "layer")?,
            },
            "swap-adjacent-row" => Self::SwapAdjacentRow {
                layer: next_index(&mut parts, "layer")?,
                row: next_index(&mut parts, "row")?,
            },
            "negate-row" => Self::NegateRow {
                layer: next_index(&mut parts, "layer")?,
                row: next_index(&mut parts, "row")?,
            },
            "set-scale" => {
                let layer = next_index(&mut parts, "layer")?;
                let row = next_index(&mut parts, "row")?;
                let value = parts
                    .next()
                    .ok_or_else(|| parse_err("缺少 scale value"))?
                    .parse::<f32>()
                    .map_err(|_| parse_err("scale value 不是 f32"))?;
                Self::SetScale { layer, row, value }
            }
            other => return Err(parse_err(format!("未知规则 `{other}`"))),
        };
        ensure_done(&mut parts)?;
        Ok(rule)
    }

    /// 规则的目标层和下一层（如果有）。
    fn next_layer<'a>(&self, net: &'a Net) -> Result<&'a Layer> {
        let index = match *self {
            Self::SwapAdjacent { layer }
            | Self::SwapAdjacentRow { layer, .. }
            | Self::NegateRow { layer, .. } => {
                layer.checked_add(1).ok_or_else(|| parse_err("层号溢出"))?
            }
            Self::Nop | Self::SetScale { .. } => {
                return Err(parse_err("该规则没有下一层"));
            }
        };
        net.layer(index).ok_or(Error::OutOfBounds {
            layer: index,
            row: 0,
            col: 0,
        })
    }
    fn require_col(&self, layer: &Layer, layer_index: usize, col: usize) -> Result<()> {
        if col >= layer.cols() {
            return Err(Error::OutOfBounds {
                layer: layer_index,
                row: 0,
                col,
            });
        }
        Ok(())
    }

    fn require_cols(
        &self,
        layer: &Layer,
        layer_index: usize,
        start: usize,
        count: usize,
    ) -> Result<()> {
        let end = start
            .checked_add(count)
            .ok_or_else(|| parse_err("列范围溢出"))?;
        if end > layer.cols() {
            return Err(Error::OutOfBounds {
                layer: layer_index,
                row: 0,
                col: end.saturating_sub(1),
            });
        }
        Ok(())
    }

    /// 由当前网络算出规则对应的原子编辑计划；只读，不改网络。
    pub fn patch(&self, net: &Net) -> Result<Patch> {
        let mut edits = Vec::new();
        match *self {
            Self::Nop => {}
            Self::SwapAdjacent { layer } => {
                let next = self.next_layer(net)?;
                self.require_cols(next, layer + 1, 0, 2)?;
                let rows = next.rows();
                let mut values = Vec::with_capacity(rows.saturating_mul(2));
                for row in 0..rows {
                    values.push(next.trit(row, 1).expect("col 1 checked"));
                    values.push(next.trit(row, 0).expect("col 0 checked"));
                }
                edits.push(Edit::SwapRows { layer, a: 0, b: 1 });
                edits.push(Edit::SetTile {
                    layer: layer + 1,
                    row_start: 0,
                    rows,
                    col_start: 0,
                    cols: 2,
                    values,
                });
            }
            Self::SwapAdjacentRow { layer, row } => {
                let next = self.next_layer(net)?;
                self.require_cols(next, layer + 1, row, 2)?;
                let rows = next.rows();
                let mut values = Vec::with_capacity(rows.saturating_mul(2));
                for r in 0..rows {
                    values.push(next.trit(r, row + 1).expect("col checked"));
                    values.push(next.trit(r, row).expect("col checked"));
                }
                edits.push(Edit::SwapRows {
                    layer,
                    a: row,
                    b: row + 1,
                });
                edits.push(Edit::SetTile {
                    layer: layer + 1,
                    row_start: 0,
                    rows,
                    col_start: row,
                    cols: 2,
                    values,
                });
            }
            Self::NegateRow { layer, row } => {
                let next = self.next_layer(net)?;
                self.require_col(next, layer + 1, row)?;
                let rows = next.rows();
                let mut values = Vec::with_capacity(rows);
                for r in 0..rows {
                    values.push(next.trit(r, row).expect("col checked").neg());
                }
                edits.push(Edit::NegateRow { layer, row });
                edits.push(Edit::SetTile {
                    layer: layer + 1,
                    row_start: 0,
                    rows,
                    col_start: row,
                    cols: 1,
                    values,
                });
            }
            Self::SetScale { layer, row, value } => {
                edits.push(Edit::SetScale {
                    layer,
                    row,
                    to: value,
                });
            }
        }
        Ok(Patch::new(edits))
    }

    /// 可执行检查：规则在当前网络上是否有定义，且所有原子编辑都通过校验。
    pub fn check(&self, net: &Net) -> Result<()> {
        self.patch(net)?.validate(net)
    }

    /// 事务式应用：`Patch::apply` 先校验全部原子编辑，失败不改网络；成功才逐条应用。
    pub fn apply(&self, net: &mut Net) -> Result<()> {
        let patch = self.patch(net)?;
        patch.apply(net)?;
        Ok(())
    }
}

impl FromStr for GaugeRule {
    type Err = Error;

    fn from_str(s: &str) -> Result<Self> {
        Self::parse(s)
    }
}

impl fmt::Display for GaugeRule {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match *self {
            Self::Nop => write!(f, "nop"),
            Self::SwapAdjacent { layer } => write!(f, "swap-adjacent {layer}"),
            Self::SwapAdjacentRow { layer, row } => {
                write!(f, "swap-adjacent-row {layer} {row}")
            }
            Self::NegateRow { layer, row } => write!(f, "negate-row {layer} {row}"),
            Self::SetScale { layer, row, value } => {
                write!(f, "set-scale {layer} {row} {value}")
            }
        }
    }
}
