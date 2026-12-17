//! 结构级 gauge 规则：解析、可执行检查与事务式应用。
//!
//! 这层规则直接对应 Lean `TritFormal.WSPGaugeDsl.GaugeRule` 的结构语义：
//!
//! - `swap-adjacent k`：第 `k` 层前两行 + 第 `k+1` 层前两列互换；
//! - `swap-adjacent-row k r`：第 `k` 层第 `r`/`r+1` 行 + 第 `k+1` 层第
//!   `r`/`r+1` 列互换；
//! - `negate-row k r`：第 `k` 层第 `r` 行取反 + 第 `k+1` 层第 `r` 列取反；
//! - `set-scale k r v`：只改第 `k` 层第 `r` 行的 f32 scale；
//! - `seq (r1) (r2)`：先 `r1` 再 `r2`，子规则仍共用一个事务。
//!
//! 解析只负责把文本变成规则；`check` / `apply` 才做可执行的结构检查。所有编辑
//! 先由 [`GaugeRule::patch`] 拼成一个 [`Patch`]，再走 `Patch::apply` 的
//! “全部校验后再逐条应用”事务语义——检查失败不会留下半改状态。
//!
//! [`canonicalize`] 是表示唯一的规范形：在隐藏层有符号置换的完整轨道上取
//! 字典序最小网络；[`normalize`] 只是它的快速预归一化，本身不保证精确不变性。

use std::fmt;
use std::str::FromStr;

use crate::edit::{Edit, Patch};
use crate::error::{Error, Result};
use crate::net::{Layer, Net};
use crate::trit::Trit;
mod canonical;
mod limit;
mod resid;
#[cfg(feature = "lean-trace")]
pub use canonical::lean_trace_fixture;
pub use canonical::{
    Canonicalization, MAX_CANDIDATES, MAX_LAYER_CANDIDATES, MAX_SCAN_WORK, MAX_SEARCH_NODES,
    canonicalize, canonicalize_with_rules,
};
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
    /// 先执行 `first`，再执行 `second`。
    Seq {
        /// 第一条子规则。
        first: Box<GaugeRule>,
        /// 第二条子规则。
        second: Box<GaugeRule>,
    },
}

fn parse_err(msg: impl Into<String>) -> Error {
    Error::Parse {
        line: 1,
        msg: msg.into(),
    }
}

fn tokenize(text: &str) -> Vec<String> {
    let mut tokens = Vec::new();
    let mut current = String::new();
    for ch in text.chars() {
        match ch {
            '(' | ')' => {
                if !current.is_empty() {
                    tokens.push(std::mem::take(&mut current));
                }
                tokens.push(ch.to_string());
            }
            ch if ch.is_whitespace() => {
                if !current.is_empty() {
                    tokens.push(std::mem::take(&mut current));
                }
            }
            ch => current.push(ch),
        }
    }
    if !current.is_empty() {
        tokens.push(current);
    }
    tokens
}

const MAX_RULE_DEPTH: usize = 128;

struct RuleParser<'a> {
    tokens: &'a [String],
    pos: usize,
}

impl<'a> RuleParser<'a> {
    fn bump(&mut self, what: &str) -> Result<&'a str> {
        let token = self
            .tokens
            .get(self.pos)
            .ok_or_else(|| parse_err(format!("缺少 {what}")))?;
        self.pos += 1;
        Ok(token.as_str())
    }

    fn expect(&mut self, want: &str) -> Result<()> {
        let got = self.bump(want)?;
        if got != want {
            return Err(parse_err(format!("期望 `{want}`，得到 `{got}`")));
        }
        Ok(())
    }

    fn nat(&mut self, what: &str) -> Result<usize> {
        let text = self.bump(what)?;
        text.parse::<usize>()
            .map_err(|_| parse_err(format!("{what} 不是非负整数: `{text}`")))
    }

    fn rule(&mut self, depth: usize) -> Result<GaugeRule> {
        if depth > MAX_RULE_DEPTH {
            return Err(parse_err(format!("规则嵌套超过上限 {MAX_RULE_DEPTH}")));
        }
        let op = self.bump("规则")?;
        match op {
            "nop" => Ok(GaugeRule::Nop),
            "swap-adjacent" => Ok(GaugeRule::SwapAdjacent {
                layer: self.nat("layer")?,
            }),
            "swap-adjacent-row" => Ok(GaugeRule::SwapAdjacentRow {
                layer: self.nat("layer")?,
                row: self.nat("row")?,
            }),
            "negate-row" => Ok(GaugeRule::NegateRow {
                layer: self.nat("layer")?,
                row: self.nat("row")?,
            }),
            "set-scale" => {
                let layer = self.nat("layer")?;
                let row = self.nat("row")?;
                let value = self
                    .bump("scale value")?
                    .parse::<f32>()
                    .map_err(|_| parse_err("scale value 不是 f32"))?;
                Ok(GaugeRule::SetScale { layer, row, value })
            }
            "seq" => {
                self.expect("(")?;
                let first = Box::new(self.rule(depth + 1)?);
                self.expect(")")?;
                self.expect("(")?;
                let second = Box::new(self.rule(depth + 1)?);
                self.expect(")")?;
                Ok(GaugeRule::Seq { first, second })
            }
            other => Err(parse_err(format!("未知规则 `{other}`"))),
        }
    }
}

impl GaugeRule {
    /// 解析单行结构规则。
    ///
    /// 原子规则用空白分隔；复合规则写成 `seq (<rule>) (<rule>)`，括号必须
    /// 成对出现，例如 `seq (swap-adjacent 0) (negate-row 0 0)`。
    pub fn parse(text: &str) -> Result<Self> {
        let tokens = tokenize(text);
        if tokens.is_empty() {
            return Err(parse_err("空规则"));
        }
        let mut parser = RuleParser {
            tokens: &tokens,
            pos: 0,
        };
        let rule = parser.rule(0)?;
        if parser.pos != tokens.len() {
            return Err(parse_err("规则尾部还有多余参数"));
        }
        Ok(rule)
    }

    /// 规则的目标层和下一层（如果有）。结构规则要求两层都不是残差层。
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
            Self::Seq { .. } => {
                return Err(parse_err("seq 没有单一下一层"));
            }
        };
        resid::plain_layer(net, index)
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
            Self::Seq {
                ref first,
                ref second,
            } => {
                let first_patch = first.patch(net)?;
                let mut scratch = net.clone();
                first_patch.apply(&mut scratch)?;
                let second_patch = second.patch(&scratch)?;
                let mut edits = first_patch.edits().to_vec();
                edits.extend_from_slice(second_patch.edits());
                return Ok(Patch::new(edits));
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

/// 一行的规范排序键：权重 + 偏置。
///
/// scale 已被规范化到 1，不参与排序；完全相同的行是同一等价类。
fn row_key(layer: &Layer, row: usize) -> Vec<i8> {
    let mut key: Vec<i8> = layer
        .row(row)
        .expect("row in range")
        .iter()
        .map(|trit| trit.to_i8())
        .collect();
    key.push(layer.bias_trit(row).expect("row in range").to_i8());
    key
}

/// 一行里第一个非零的三值量：先看权重，再看偏置。
fn first_nonzero(layer: &Layer, row: usize) -> Option<Trit> {
    let weights = layer.row(row)?;
    weights
        .iter()
        .copied()
        .chain(std::iter::once(layer.bias_trit(row)?))
        .find(|trit| *trit != Trit::Zero)
}

/// 生成把隐藏层行序和行符号规范化的规则序列。
///
/// 对每一层（含输出层）先把所有行的 scale 改成 1；再对隐藏层
/// `0..depth-1` 依次做：
///
/// 1. 若第 `r` 行的首个非零 `(权重, 偏置)` 是 `Neg`，发一条
///    `negate-row k r`；
/// 2. 按 `(权重, 偏置)` 的字典序，用 `swap-adjacent-row k j` 做冒泡排序。
///
/// 从第 0 层推进到最后一层隐藏层：第 `k` 层的列置换/取反只会改第 `k+1`
/// 层的输入侧，等处理到第 `k+1` 层时会被重新规范化。输出层不做行置换/取反，
/// 因为那会改变前向函数；但它的 scale 也只影响 f32 读数，统一改成 1。
/// 带残差跳连的层直接拒绝。
///
/// Lean 锚点：本函数的 scale 部分逐行对应 `StateSearch.scaleRulesUpTo`；
/// `scaleRulesUpTo_eq_unitScale` 证该规则序列执行完恰好得到
/// `unitScaleLayer`，`stateUniformScale_unitScale` 再给整栈均匀为 1。
/// 结构规则部分对应 `StateSearch.gaugeRule_apply_uniform` /
/// `applyRules_uniform`：`NegateRow` 与 `SwapAdjacentRow` 保持均匀 scale，
/// 所以整张规则表不会把 scale 改回非 1 值；`canonical.rs` 的
/// `normalize_rules_only_use_uniform_preserving_edits` 逐条检查生成表。
/// 整条逐层交错规则表的递归拼接对应 `StateSearch.normalizeRuleListRows`；
/// `normalizeRuleListRows_prefixUniform` 证前缀均匀沿层表推进，
/// `normalizeRuleListRows_stateUniform` 证任意形状良好的层表执行完整表后
/// 整栈 scale 全为 1。规则形状由 `StateSearch.firstNonzero` /
/// `negateRulesFor` / `structuralRulesFor` / `structuralRuleTable` 建模，
/// `normalizeRuleListRows_stateUniform_rustShape` 直接覆盖“逐行取反 + 相邻行
/// 换位”这一类表。冒泡排序的具体换位序列仍是 Lean 的参数 `swaps`，
/// `row_key` 字典序比较尚未形式化。
pub fn normalize_rules(net: &Net) -> Result<Vec<GaugeRule>> {
    if let Some(layer) = net.layers().iter().position(Layer::is_residual) {
        return Err(Error::Wire(format!(
            "gauge normalization 不支持残差层（第 {layer} 层）"
        )));
    }

    let mut scratch = net.clone();
    let mut rules = Vec::new();

    for layer in 0..net.depth() {
        let rows = scratch.layer(layer).expect("layer index checked").rows();

        for row in 0..rows {
            if scratch
                .layer(layer)
                .expect("layer index checked")
                .scale(row)
                != Some(1.0)
            {
                let rule = GaugeRule::SetScale {
                    layer,
                    row,
                    value: 1.0,
                };
                rule.patch(&scratch)?.apply_edits_only(&mut scratch)?;
                limit::push(&mut rules, rule)?;
            }
        }

        if layer + 1 == net.depth() {
            continue;
        }

        for row in 0..rows {
            let negate = matches!(
                first_nonzero(scratch.layer(layer).expect("layer index checked"), row),
                Some(Trit::Neg)
            );
            if negate {
                let rule = GaugeRule::NegateRow { layer, row };
                rule.patch(&scratch)?.apply_edits_only(&mut scratch)?;
                limit::push(&mut rules, rule)?;
            }
        }

        let keys: Vec<Vec<i8>> = (0..rows)
            .map(|row| row_key(scratch.layer(layer).expect("layer index checked"), row))
            .collect();
        let mut order: Vec<usize> = (0..rows).collect();
        for pass in 0..rows {
            for j in 0..rows.saturating_sub(1).saturating_sub(pass) {
                if keys[order[j]] > keys[order[j + 1]] {
                    let rule = GaugeRule::SwapAdjacentRow { layer, row: j };
                    rule.patch(&scratch)?.apply_edits_only(&mut scratch)?;
                    limit::push(&mut rules, rule)?;
                    order.swap(j, j + 1);
                }
            }
        }
    }

    Ok(rules)
}

/// 把规范化规则序列折叠成一条 `seq`；空序列返回 `nop`。
///
/// 折叠后的规则仍然只走一个 [`Patch`] 事务，失败时原网络不变。
pub fn normalize_rule(net: &Net) -> Result<GaugeRule> {
    Ok(limit::fold_balanced(normalize_rules(net)?))
}

/// 快速预归一化：按 [`normalize_rules`] 执行一次行符号/行序修正；原网络不被修改。
///
/// 所有 scale 统一为 1；隐藏层行取反到首个非零 `(权重, 偏置)` 为正，并按该
/// 键字典序排序。它保持三值 `forward`，但会改变 f32 `readout` 的 scale 读数。
/// 输出层不排序，残差层被拒绝。
///
/// 这不是表示唯一的规范形：重复行或全零行仍可能留下不同的行序/符号。需要精确
/// 表示唯一时用 [`canonicalize`]。
pub fn normalize(net: &Net) -> Result<Net> {
    let mut out = net.clone();
    for rule in normalize_rules(net)? {
        rule.patch(&out)?.apply_edits_only(&mut out)?;
    }
    Ok(out)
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
            Self::Seq {
                ref first,
                ref second,
            } => write!(f, "seq ({first}) ({second})"),
        }
    }
}

#[cfg(test)]
mod normalize_tests {
    use super::*;

    #[test]
    fn normalize_is_idempotent_on_random_nets() {
        // normalize 的契约是“快而永远成功的预归一化”：scale 全 1、隐藏层行
        // 已取反并排序，所以第二次 normalize 不应再产生任何改写。
        for shape in [
            &[3usize, 4, 3, 2][..],
            &[3, 5, 2],
            &[3, 4, 2],
            &[4, 4, 4, 2],
        ] {
            for seed in 0u64..4 {
                let net = Net::random(shape, seed).unwrap();
                let once = normalize(&net).unwrap();
                let twice = normalize(&once).unwrap();
                assert_eq!(twice, once, "{shape:?} seed {seed}: normalize 应幂等");
            }
        }
    }

    #[test]
    fn normalize_sorts_hidden_rows_and_flips_first_nonzero() {
        // `normalize_rules` 的排序/取反正确性目前没有 Lean 排序证明，这里用
        // oracle 测试锚定：隐藏层按 `row_key` 升序，且首个非零不再是 Neg。
        for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 4, 2]] {
            for seed in 0u64..4 {
                let net = Net::random(shape, seed).unwrap();
                let normalized = normalize(&net).unwrap();
                for layer in 0..normalized.depth().saturating_sub(1) {
                    let l = normalized.layer(layer).unwrap();
                    for row in 0..l.rows().saturating_sub(1) {
                        assert!(
                            row_key(l, row) <= row_key(l, row + 1),
                            "{shape:?} seed {seed} layer {layer}: 第 {row} 行键大于下一行"
                        );
                    }
                    for row in 0..l.rows() {
                        assert!(
                            !matches!(first_nonzero(l, row), Some(Trit::Neg)),
                            "{shape:?} seed {seed} layer {layer} row {row}: 首个非零仍为 Neg"
                        );
                    }
                }
            }
        }
    }
}
